"use strict";
const admin = require("firebase-admin");
const {FieldValue, FieldPath, Timestamp} = require("firebase-admin/firestore");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {isDeepStrictEqual: equal} = require("node:util");
const {localMutationSupport: core, firestoreValue} = require("../products/productVariantsC1");
const {variantReadSupport: reads} = require("../products/productVariantsReadB2A");
const commercial = require("../contracts/productCommercialC5");
const {projectCommercialRead} = require("../contracts/productCommercialPersistenceC5");
const {evaluateProductEligibility} = require("../contracts/productEligibilityC5");
const shared = require("./commercialOperationContext");
const v2 = require("./saleV2Contract");
const f10 = require("../products/f10Admission");
const protocol = "confirmVariantSaleV1";
const {normalizeSalePayments}=require("./splitPaymentBreakdown");
const fail = (reason, code = "failed-precondition") => { throw new HttpsError(code, reason, {reason}); };
function environment(db) { f10.environment(db); }
function integer(v, positive = false) {
  if (!Number.isSafeInteger(v) || Object.is(v, -0) || v < (positive ? 1 : 0)) throw new TypeError("Invalid safe integer.");
  return v;
}
function parse(raw) {
  if(raw?.schemaVersion===5)return require("./unifiedVariantCommand").parse(raw);
  v2.keys(raw, ["schemaVersion", "requestId", "saleId", "scope", "origin", "saleKind", "expectedAdmissionEpoch",
    "items", "expectedTotalCents", "paymentMethod", "notes", "customerId", "f10Admission", "payments"],
    ["schemaVersion", "requestId", "saleId", "scope", "origin", "saleKind", "items", "expectedTotalCents", "paymentMethod", "notes", "customerId"]);
  if (raw.schemaVersion !== 3 || raw.origin !== "online" || raw.saleKind !== "instant" ||
      core.stableId(raw.requestId) !== core.stableId(raw.saleId) || raw.requestId.length > 128 ||
      !["Dinheiro", "PIX", "Cartão de crédito", "Cartão de débito", "Misto"].includes(raw.paymentMethod) ||
      raw.customerId !== null || typeof raw.notes !== "string" || raw.notes.length > 2048 ||
      !Array.isArray(raw.items) || !raw.items.length || raw.items.length > 100) throw new TypeError("Invalid online variant sale.");
  const seen = new Set(); let total = 0;
  const items = raw.items.map(item => {
    v2.keys(item, ["productId", "variantId", "quantity", "expectedUnitPriceCents"]);
    const productId = core.stableId(item.productId), variantId = core.stableId(item.variantId);
    const key = JSON.stringify([productId, variantId]);
    if (seen.has(key)) throw new TypeError("Duplicate item tuple.");
    seen.add(key);
    const quantity = integer(item.quantity, true), price = integer(item.expectedUnitPriceCents, true);
    total = integer(total + integer(quantity * price));
    return {productId, variantId, quantity, expectedUnitPriceCents: price};
  }).sort((a, b) => {
    const ka = JSON.stringify([a.productId, a.variantId]), kb = JSON.stringify([b.productId, b.variantId]);
    return ka < kb ? -1 : ka > kb ? 1 : 0;
  });
  if (integer(raw.expectedTotalCents, true) !== total || v2.priceCents(total / 100) !== total) throw new TypeError("Invalid total.");
  if (raw.f10Admission && Object.hasOwn(raw,"expectedAdmissionEpoch")) throw new TypeError("Ambiguous admission epoch.");
  const payments=normalizeSalePayments(raw.paymentMethod, raw.payments, total);
  return core.canonical({...raw, ...(payments?{payments}:{}), scope:core.scopeOf(raw.scope), items,
    ...(raw.f10Admission ? {f10Admission:f10.token(raw.f10Admission)} : {expectedAdmissionEpoch:integer(raw.expectedAdmissionEpoch,true)})});
}
async function admission(tx, db, store) {
  const current=(await tx.get(f10.ref(db,store.id))).data();
  if(current?.mode==="catalog-only")return require("../products/f10VariantSalesAdmission").authorize(tx,db,store.id);
  f10.environment(db,true);
  require('../pilot/pilotWriterPolicy').assertNewEffects(db,store.id);
  const control = await f10.read(tx, db, store.id);
  if (control.state !== "enabled") fail("f10-new-operations-blocked");
  const protection=await require("../pilot/pilotWriterPolicy").protectedPolicy(tx,db,store.id);
  if(control.pilotWriterEpoch!==protection.epoch)fail("f10-protection-binding-stale");
  return {contract:f10.CONTRACT,epoch:control.epoch};
}
function eligibleSubscription(data) {
  if (!["active", "trial", "overdue"].includes(data.subscriptionStatus ?? "trial")) fail("subscription-ineligible");
}
async function profile(tx, ref, context, entity) {
  const s = await tx.get(ref.collection("commercialProfiles").doc("current"));
  const snap = s.exists ? {exists: true, ...reads.snapshot(s)} : {exists: false};
  const p = projectCommercialRead(context, {exists: true, data: entity.data, updateTime: entity.updateTime}, snap);
  if (p.status !== "commercialV1") fail("variant-commercial-unavailable");
  return {projection: p, snapshot: snap};
}
function context(scope, productId, variantId) {
  return {projectId: scope.projectId, storeId: scope.storeId, productId, variantId, kind: variantId === null ? "variantParent" : "variant"};
}
async function readParent(tx, store, scope, productId) {
  // Use C1/C2/B02's structural, COD and exact snapshot checks.
  let p;
  try { p = await reads.readParent(tx, store, productId); } catch (e) {
    if (e instanceof TypeError || e instanceof RangeError) fail("invalid-variant-parent"); throw e;
  }
  if (!p || p.parent.data.isArchived !== false) fail("variant-parent-unavailable");
  if (p.parent.data.quantidade !== 0 || !Array.isArray(p.parent.data.lotes) || p.parent.data.lotes.length ||
      typeof p.parent.data.name !== "string" || !p.parent.data.name.trim()) fail("invalid-parent-commercial-state");
  p.commercial = await profile(tx, p.ref, context(scope, productId, null), p.parent);
  return p;
}
async function leaf(tx, store, scope, p, saved) {
  if (!saved.exists) fail("variant-unavailable");
  let row;
  try { row = await reads.readVariant(tx, store, p.ref, p.parentDto, saved); } catch (e) {
    if (e instanceof TypeError || e instanceof RangeError) fail("invalid-variant-state"); throw e;
  }
  if (row.data.isArchived !== false) fail("variant-archived");
  const c = await profile(tx, saved.ref, context(scope, p.ref.id, saved.id), row);
  const identity = {productId: p.ref.id, variantId: saved.id};
  const check = evaluateProductEligibility({protocol: "futureV3", operation: "read",
    scope: {projectId: scope.projectId, storeId: scope.storeId}, identity,
    entity: {exists: true, ...row}, commercial: c.snapshot,
    parent: {scope: {projectId: scope.projectId, storeId: scope.storeId}, identity: {productId: p.ref.id, variantId: null},
      entity: {exists: true, data: p.parent.data, updateTime: p.parent.updateTime}, commercial: p.commercial.snapshot}});
  if (check.status !== "compatible") fail(check.reason);
  // Explicit new online confirmation contract. The old futureV3 sale predicate
  // remains blocked; a read/DTO candidate alone never authorizes a sale.
  const resolved = commercial.resolveCommercial(p.commercial.projection.configuration, c.projection.configuration);
  if (p.commercial.projection.configuration.priceCents.state !== "value" || resolved.priceCents.state !== "value" ||
      !Number.isSafeInteger(resolved.priceCents.value) || resolved.priceCents.value <= 0) fail("effective-price-unavailable");
  v2.priceCents(resolved.priceCents.value / 100); // Lossless legacy historical projection.
  const attributes = row.data.attributes.map(pair => {
    const a = p.parentDto.attributeDefinitions.find(a => a.attributeId === pair.attributeId);
    return {...pair, attributeLabel: a.label, valueLabel: a.values.find(v => v.valueId === pair.valueId).label};
  });
  return {row, resolved, attributes, parentName: p.parent.data.name,
    name: `${p.parent.data.name} — ${attributes.map(a => a.attributeLabel + ": " + a.valueLabel).join(" · ")}`,
    identity, price: resolved.priceCents.value, snapshot: saved.data()};
}
function receipt(store, saleId) { return store.collection("auditLogs").doc("variant-sale-v1-" + v2.hash(saleId)); }
function crossProtocolSlots(store, saleId) {
  // Explicit reservations, never counterfeit F9 results. Existing protocols
  // reject an incompatible protocol in their own private identity slot. Reads
  // and creates serialize BOTH directions, including rejected F10 commands.
  return ["sale-v2-", "deferred-sale-v1-", "offline-sale-v1-"].map(prefix =>
    store.collection("auditLogs").doc(prefix + v2.hash(saleId)));
}
function replay(saved, input) {
  const raw = saved.data();
  if (raw.actorUid !== input.scope.uid) fail("result-access-denied", "permission-denied");
  if (raw.protocol !== protocol || !equal(raw.command, input)) return {status: "identity-conflict", saleId: input.saleId};
  if (raw.schemaVersion !== input.schemaVersion || ![3,5].includes(raw.schemaVersion) || !(raw.createdAt instanceof Timestamp) ||
      !["confirmed", "rejected"].includes(raw.result?.status) || raw.result.saleId !== input.saleId) fail("invalid-variant-sale-receipt");
  return {...raw.result, replayed: true};
}
async function execute(db, request, queryOnly = false) {
  environment(db);
  const input = core.validate(() => parse(request.data));
  const admit = input.f10Admission ? f10.admission(db, input.f10Admission) : null;
  const writerAdmit=input.schemaVersion===5?require("./storeWriterAdmission").createStoreWriterAdmission(db,"confirmUnifiedVariantSaleV1",request.auth?.uid):null;
  return db.runTransaction(async tx => {
    const {store, data, role} = await shared.authorize(tx, db, request.auth, input.scope);
    const proof = receipt(store, input.saleId), saved = await tx.get(proof);
    if (saved.exists) return replay(saved, input);
    const saleRef = store.collection("sales").doc(input.saleId);
    if ((await tx.get(saleRef)).exists) return {status: "identity-conflict", saleId: input.saleId};
    const slots = crossProtocolSlots(store, input.saleId);
    for (const slot of slots) if ((await tx.get(slot)).exists) return {status: "identity-conflict", saleId: input.saleId};
    if (queryOnly) return {status: "not-recorded", saleId: input.saleId, definitive: false};
    if (!admit) fail("f10-historical-command-read-only");
    const control=(await tx.get(f10.ref(db,store.id))).data();
    if(input.schemaVersion===5){
      if(require("../products/f10AndroidOnlineAdmission").platform(db,request)==="android-online")
        await require("../products/f10AndroidOnlineAdmission").authorize(tx,db,store.id,input.f10Admission.epoch);
      else await require("../products/f10UnifiedSalesAdmission").authorize(tx,db,store.id,input.f10Admission.epoch);
      await require("../pilot/pilotWriterPolicy").legacyAllowed(tx,db,store.id);
      await writerAdmit(tx,store.id);
    }
    else if(control?.mode==="catalog-only")await require("../products/f10VariantSalesAdmission").authorize(tx,db,store.id,input.f10Admission.epoch);
    else await admit(tx, store.id);
    if(input.schemaVersion!==5&&require("../products/f10AndroidOnlineAdmission").platform(db,request)!=="web-online")fail("f10-android-unified-schema-required");
    eligibleSubscription(data);
    const prepared = []; let result,customerName=null;
    try {
      if(input.saleKind==="deferred"){
        const customer=await tx.get(store.collection("customers").doc(input.customerId));
        if(!customer.exists||customer.data().isArchived===true||typeof customer.data().name!=="string"||!customer.data().name.trim())fail("customer-unavailable");
        customerName=customer.data().name;
      }
      const parents = new Map();
      for (const item of input.items) {
        if(input.schemaVersion===5&&!item.variantId){
          const ref=store.collection("products").doc(item.productId),saved=await tx.get(ref),profile=await tx.get(ref.collection("commercialProfiles").doc("current"));
          if(!saved.exists)fail("product-unavailable");const d=saved.data();
          for(const operation of ["read","sale"]){const status=evaluateProductEligibility({protocol:"legacyV2",operation,
            scope:{projectId:input.scope.projectId,storeId:store.id},identity:{productId:item.productId,variantId:null},
            entity:shared.eligibilitySnapshot(saved,operation==="read"?shared.structuralFields:[...shared.structuralFields,"isArchived","price","costPrice"]),commercial:shared.eligibilitySnapshot(profile)});
            if(status.status!=="compatible")fail("simple-product-ineligible");}
          for(const c of ["variants","variantCombinations"])if(!(await tx.get(ref.collection(c).limit(1))).empty)fail("simple-product-has-variants");
          if(d.isArchived===true||typeof d.name!=="string"||!d.name.trim())fail("product-unavailable");
          let price;try{price=v2.priceCents(d.price);}catch(_){fail("invalid-current-price");}if(price!==item.expectedUnitPriceCents)fail("price-conflict");
          prepared.push({ref,patch:shared.stock(d,item.quantity),historical:{productId:item.productId,name:d.name,quantity:item.quantity,price:price/100,unitPriceCents:price,subtotalCents:price*item.quantity},stockBefore:firestoreValue(d)});
          prepared[prepared.length-1].stockAfter=firestoreValue({...d,...prepared[prepared.length-1].patch});continue;
        }
        if (!parents.has(item.productId)) parents.set(item.productId, await readParent(tx, store, input.scope, item.productId));
        const p = parents.get(item.productId), ref = p.ref.collection("variants").doc(item.variantId);
        const v = await leaf(tx, store, input.scope, p, await tx.get(ref));
        if (v.price !== item.expectedUnitPriceCents) fail("price-conflict");
        const patch = shared.stock(v.snapshot, item.quantity);
        const historical = {productId: item.productId, variantId: item.variantId, name: v.name,
          parentName: v.parentName, variantName: v.row.data.name ?? null, attributes: v.attributes,
          cod: v.row.data.cod ?? null, parentCod: p.parent.data.cod ?? null,
          quantity: item.quantity, price: v.price / 100, unitPriceCents: v.price,
          subtotalCents: integer(v.price * item.quantity), commercialSnapshot: v.resolved};
        prepared.push({ref, patch, historical, stockBefore: firestoreValue(v.snapshot),
          stockAfter: firestoreValue({...v.snapshot, ...patch})});
      }
      result = {status: "confirmed", saleId: input.saleId, requestId: input.requestId,
        totalCents: input.expectedTotalCents, replayed: false};
    } catch (e) {
      if (!(e instanceof HttpsError) || e.code !== "failed-precondition") throw e;
      result = {status: "rejected", saleId: input.saleId, requestId: input.requestId, reason: e.details.reason, replayed: false};
    }
    const now = FieldValue.serverTimestamp();
    if (result.status === "confirmed") {
      for (const row of prepared) tx.update(row.ref, {...row.patch, updatedAt: now});
      const deferred=input.saleKind==="deferred",installments=deferred?require("./createDeferredSaleV1").planDeferredInstallments({...input.deferred,expectedTotalCents:input.expectedTotalCents}):[];
      tx.create(saleRef, {schemaVersion: input.schemaVersion, commercialProtocol: protocol, totalAmount: input.expectedTotalCents / 100,
        totalCents: input.expectedTotalCents, totalPaidAmount: deferred?0:input.expectedTotalCents / 100,paidAmount:deferred?0:input.expectedTotalCents/100,
        products: prepared.map(p => p.historical), createdAt: now, storeId: store.id,
        notes: input.notes, paymentMethod: input.paymentMethod, ...(input.payments?{payments:input.payments}:{}), isPaid: !deferred, customerId: deferred?input.customerId:null, customerName,
        ...(deferred?{installmentCount:installments.length,installments,dueDate:installments[0].dueDate,deferredCalendar:input.deferred}:{}),
        localSaleId: input.saleId, syncOrigin: "online", createdBy: input.scope.uid, fiscalStatus: "f10-fiscal-not-enabled"});
    }
    tx.create(proof, {schemaVersion: input.schemaVersion, protocol, command: input, result, actorUid: input.scope.uid, role,
      stock: result.status === "confirmed" ? prepared.map(p => ({identity: {productId: p.historical.productId,
        variantId: p.historical.variantId??null}, before: p.stockBefore, after: p.stockAfter})) : [], createdAt: now});
    for (const slot of slots) tx.create(slot, {schemaVersion: 1, protocol: "f10-sale-identity-reservation-v1",
      saleId: input.saleId, storeId: store.id, actorUid: input.scope.uid, receiptPath: proof.path, createdAt: now});
    return result;
  });
}
async function choices(db, request) {
  environment(db);
  const input = core.validate(() => {v2.keys(request.data, ["scope", "productId","saleSchemaVersion"],["scope","productId"]);
    if(request.data.saleSchemaVersion!==undefined&&request.data.saleSchemaVersion!==5)throw new TypeError("Unsupported sale schema.");
    return {scope: core.scopeOf(request.data.scope), productId: core.stableId(request.data.productId),unified:request.data.saleSchemaVersion===5};});
  return db.runTransaction(async tx => {
    const {store, data} = await shared.authorize(tx, db, request.auth, input.scope);
    eligibleSubscription(data);
    const platform=require("../products/f10AndroidOnlineAdmission").platform(db,request);
    let epoch,unified=false;
    if(platform==="android-online"){
      if(!input.unified)fail("f10-android-unified-schema-required");
      epoch=await require("../products/f10AndroidOnlineAdmission").authorize(tx,db,store.id);unified=true;
    }else{
      epoch=await admission(tx,db,store);
      if(input.unified)try{epoch=await require("../products/f10UnifiedSalesAdmission").authorize(tx,db,store.id);unified=true;}catch(_){/* original checkout remains available */}
    }
    const p = await readParent(tx, store, input.scope, input.productId);
    const rows = await tx.get(p.ref.collection("variants").orderBy(FieldPath.documentId()).limit(201));
    if (rows.size > 200) fail("variant-selection-limit");
    const variants = [];
    for (const saved of rows.docs) {
      try {
        const v = await leaf(tx, store, input.scope, p, saved);
        variants.push({...v.identity, name: v.name, attributes: v.attributes, cod: v.row.data.cod ?? null,
          unitPriceCents: v.price, availableQuantity: v.row.data.quantidade,
          status: v.row.data.quantidade > 0 ? "available" : "out-of-stock"});
      } catch (e) {
        if (!(e instanceof HttpsError) || e.details?.reason !== "variant-archived") throw e;
        variants.push({productId: p.ref.id, variantId: saved.id, status: "archived"});
      }
    }
    return {status: "available", scope: input.scope, productId: p.ref.id, parentName: p.parent.data.name,
      f10Admission: epoch, platform, variants,saleSchemaVersion:unified?5:3,features:unified?["mixed","split","deferred"]:["split"]};
  });
}
const wrap = fn => onCall({region: "us-central1", timeoutSeconds: 60, enforceAppCheck: true}, request => {
  if (!request.auth?.uid) fail("authentication-required", "unauthenticated");
  return fn(admin.firestore(), request);
});
module.exports = {confirmVariantSaleV1: wrap((db, r) => execute(db, r)),
  getVariantSaleResultV1: wrap((db, r) => execute(db, r, true)),
  getVariantSaleChoicesV1: wrap(choices), execute, choices, parse, environment,
  variantSaleReadSupport: {readParent, leaf, integer}};
