"use strict";
const pilotPolicy=require('../pilot/pilotWriterPolicy');
const pilotContexts=new WeakMap();
const target = require('../pilot/pharmacyProductionTarget');
const {assertStockIntent,stockWrite} = require('./simpleProductStockIntent');

const {createHash} = require("node:crypto");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const {createStoreWriterAdmission} = require("../sales/storeWriterAdmission");
const {validateUpdateProductInput} = require("./updateProductContract");
const {normalizeCod, prepareCodeChange} = require("./productCodeReservation");
const {evaluateProductEligibility} = require("../contracts/productEligibilityC5");
const {hasProductVariantStructure} = require("./productVariantStructureC5");

const roles = new Set(["admin", "gerente", "operador"]);
const editAppIds = new Set([
  "1:294766590074:web:fbe25231b8ef11d8afe3c3",
  "1:294766590074:android:f993b08bb3f300b2afe3c3",
]);
const text = (value) => typeof value === "string" ? value.trim().toLowerCase() : "";
const hash = (value) => createHash("sha256").update(JSON.stringify(value)).digest("hex");

function hasCommercialAccess(store) {
  const status = text(store.subscriptionStatus ?? "trial");
  const paid = ["pro", "business"].includes(text(store.subscriptionType));
  if (store.blockedAt != null) return false;
  if (status === "overdue" || (status === "active" && paid)) return true;
  if (status !== "trial" && status !== "active") return false;

  const end = store.trialEndDate;
  if (end instanceof admin.firestore.Timestamp) return end.toMillis() > Date.now();
  if (typeof end !== "string") return false;
  // Match the explicitly zoned ISO dates accepted by the published Rules.
  const iso = end.trim().toUpperCase();
  const match = /^(\d{4})-(\d{2})-(\d{2})T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,9})?(Z|[+-](?:(?:0\d|1[0-3]):[0-5]\d|14:00))$/.exec(iso);
  if (!match || match[1] === "0000" || match[4] === "-00:00") return false;
  const calendar = new Date(`${match[1]}-${match[2]}-${match[3]}T00:00:00Z`);
  return Number.isFinite(calendar.valueOf()) && calendar.toISOString().slice(0, 10) === iso.slice(0, 10) &&
    Date.parse(iso) > Date.now();
}
function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.keys(value).sort().map((key) => [key, canonical(value[key])]));
  }
  return value;
}

const updateProduct = onCall({region:"us-central1",enforceAppCheck:true,timeoutSeconds: 30, memory: "256MiB"}, async (request) => {
  const pilot=pilotContexts.get(request);pilotContexts.delete(request);
  if (!request.auth) throw new HttpsError("unauthenticated", "É necessário estar autenticado.");
  let input;
  try {
    // Own presence must not disappear through the frozen enumerable-key normalizer.
    if (request.data && (Object.hasOwn(request.data, "variantId") ||
        (request.data.product && Object.hasOwn(request.data.product, "variantId")))) {
      throw new TypeError("variantId não é aceito pela edição legada.");
    }
    input = validateUpdateProductInput(request.data);
  } catch (error) {
    if (error instanceof TypeError || error instanceof RangeError) {
      throw new HttpsError("invalid-argument", error.message);
    }
    throw error;
  }
  const {productId, requestId, product, codSupplied, stockIntent, queryOnly} = input;
  let lots;
  try {
    lots = product.lotes.map((lot) => ({
      quantidade: lot.quantidade, validade: admin.firestore.Timestamp.fromMillis(lot.validadeMs),
    }));
  } catch (_) {
    throw new HttpsError("invalid-argument", "Um lote possui validade inválida.");
  }
  const db = admin.firestore();
  const uid = request.auth.uid;
  const requestHash = hash(canonical({contract:"simple-product-edit-1",productId, product, codSupplied,stockIntent}));
  const admitWriter = pilot ? pilot.composition.makeAdmission(db,uid,{scope:pilot.scope,requestId,items:[{productId}]}) : createStoreWriterAdmission(db, "updateProduct", uid);
  return db.runTransaction(async (transaction) => {
    const profile = await transaction.get(db.collection("users").doc(uid));
    const user = profile.data();
    if (!profile.exists || !roles.has(text(user.role)) || text(user.accessStatus) === "revoked") {
      throw new HttpsError("permission-denied", "Usuário não autorizado a editar produtos.");
    }
    const storeId = user.storeId;
    if (typeof storeId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(storeId)) {
      throw new HttpsError("permission-denied", "Perfil do usuário não possui loja válida.");
    }
    if(pilot && (storeId!==pilot.scope.storeId || pilot.scope.uid!==uid))throw new HttpsError("permission-denied","pilot-product-store-changed");
    const storeRef = db.collection("stores").doc(storeId);
    if(!pilot && (process.env.FIRESTORE_EMULATOR_HOST||process.env.FIREBASE_AUTH_EMULATOR_HOST||process.env.FUNCTIONS_EMULATOR||db.projectId!=="store-connect-app"||process.env.GCLOUD_PROJECT!==db.projectId||process.env.SIMPLE_PRODUCT_EDIT_PROJECT!==db.projectId||
       !editAppIds.has(request.app?.appId))) {
      // Synthetic tests must explicitly use their own demo project/target.
      if(!/^demo-/.test(db.projectId)||process.env.GCLOUD_PROJECT!==db.projectId||process.env.FIRESTORE_EMULATOR_HOST!=="127.0.0.1:8298"||process.env.SIMPLE_PRODUCT_EDIT_STORE_ID!==storeId)
        throw new HttpsError("permission-denied","Destino de edição não autorizado.");
    }
    const store = await transaction.get(storeRef);
    if (!store.exists) {
      throw new HttpsError("not-found", "Loja não encontrada.");
    }
    const receiptRef = storeRef.collection("auditLogs").doc(hash(["updateProduct", storeId, uid, requestId]));
    const receipt = await transaction.get(receiptRef);
    if (receipt.exists) {
      const saved = receipt.data();
      if (saved.action !== "product_updated" || saved.entityId !== productId ||
          saved.storeId !== storeId || saved.performedBy?.uid !== uid || saved.requestHash !== requestHash) {
        throw new HttpsError("already-exists", "Este requestId já foi utilizado com outro conteúdo.",
          {reason: "request-id-reused"});
      }
      return {success: true, productId, replayed: true};
    }
    if(queryOnly||pilot?.queryOnly)return {success:false,productId,requestId,status:"not-recorded",definitive:false};
    if(!pilot && process.env.SIMPLE_PRODUCT_EDIT_WRITES!=="enabled")throw new HttpsError("failed-precondition","Edição temporariamente desabilitada.");
    if (!hasCommercialAccess(store.data())) {
      throw new HttpsError("failed-precondition", "Loja sem acesso comercial para editar produtos.", {reason: "store-commercial-access-denied"});
    }
    let admissionCommit;
    if(pilot){admissionCommit=await admitWriter(transaction,storeId);}
    else {
    await pilotPolicy.legacyAllowed(transaction,db,storeId);
    if (Object.hasOwn(store.data(), "pilotSimpleWriterContract")) {
      throw new HttpsError("failed-precondition", "pilot-writer-contract-required", {reason: "pilot-writer-contract-required"});
    }
    // In PROD the shared legacy guard checks pilot policy only for its registered pilot.
    if (db.projectId === "store-connect-app" && !target.isProductionStore(storeId) &&
        (await transaction.get(pilotPolicy.ref(db, storeId))).exists) {
      throw new HttpsError("failed-precondition", "pilot-writer-contract-required", {reason: "pilot-writer-contract-required"});
    }
    const commercialControl = await transaction.get(db.collection("storeWriterAdmission").doc(storeId));
    if (commercialControl.exists || db.projectId !== "store-connect-app") {
      admissionCommit = await admitWriter(transaction, storeId);
    } else {
      // Only the basic product writer recognizes this server-owned bootstrap grant.
      // An existing commercial policy, even if invalid or paused, always wins.
      const grant = (await transaction.get(db.collection("productEditAdmission").doc(storeId))).data();
      if (grant?.schemaVersion !== 1 || grant.contract !== "simple-product-edit-1" ||
          grant.storeId !== storeId || grant.projectId !== db.projectId || grant.enabled !== true ||
          grant.createdBy !== "system:bootstrapStore" || !(grant.createdAt instanceof admin.firestore.Timestamp)) {
        throw new HttpsError("failed-precondition", "Admissão de edição recusada.", {reason: "writer-admission-denied"});
      }
    }
    }
    const productRef = storeRef.collection("products").doc(productId);
    const snapshot = await transaction.get(productRef);
    if (!snapshot.exists) throw new HttpsError("not-found", "Produto não encontrado.");
    const current = snapshot.data();
    const commercial = await transaction.get(productRef.collection("commercialProfiles").doc("current"));
    // Exact C5 cadastral dependencies only: unrelated SDK metadata and invalid
    // legacy price/stock/fiscal remain available to the historical V1 writer.
    const fields = ["productKind", "variantSchemaVersion", "productId", "variantId",
      "attributes", "attributeDefinitions", "priceCents", "costCents", "commercial", "commercialProfiles"];
    const data = Object.fromEntries(fields.filter(key => Object.hasOwn(current, key)).map(key => [key, current[key]]));
    const time = value => ({seconds: String(value.seconds), nanoseconds: value.nanoseconds});
    let eligibility;
    try {
      eligibility = evaluateProductEligibility({protocol: "legacyV1", operation: "cadastral",
        scope: {projectId: admin.app().options.projectId, storeId},
        identity: {productId, variantId: null},
        entity: {exists: true, data, updateTime: time(snapshot.updateTime)},
        commercial: commercial.exists ? {exists: true, data: commercial.data(), updateTime: time(commercial.updateTime)} : {exists: false}});
    } catch (error) {
      if (!(error instanceof TypeError || error instanceof RangeError)) throw error;
      throw new HttpsError("failed-precondition", "Produto incompatível com a edição legada.",
        {reason: "invalid-eligibility-snapshot"});
    }
    if (eligibility.status !== "compatible") {
      throw new HttpsError("failed-precondition", "Produto incompatível com a edição legada.",
        {reason: eligibility.reason});
    }
    if (await hasProductVariantStructure(transaction, productRef)) {
      throw new HttpsError("failed-precondition", "Produto incompatível com a edição legada.",
        {reason: "variant-structure-not-supported"});
    }
    const newCod = codSupplied ? (product.cod || "") : normalizeCod(current.cod);
    if (current.isArchived === true && newCod !== normalizeCod(current.cod)) {
      throw new HttpsError("failed-precondition", "O COD de produto arquivado deve ser preservado.",
        {reason: "archived-product-cod-immutable"});
    }
    assertStockIntent(current,stockIntent);
    const applyCodeChange = await prepareCodeChange(transaction, storeRef, productId, current.cod, newCod);
    const persisted = {...product, ...stockWrite(stockIntent,product.quantidade,lots), name_lowercase: product.name.toLowerCase()};
    if(stockIntent.mode==="preserve"){delete persisted.quantidade;delete persisted.lotes;}
    persisted.cod = newCod || admin.firestore.FieldValue.delete();
    if (product.fiscal) {
      // Matches the former operational update rules: no new subscription gate.
      persisted.fiscal = {...product.fiscal, updatedAt: admin.firestore.FieldValue.serverTimestamp()};
    }
    if(admissionCommit)admissionCommit();
    applyCodeChange();
    transaction.update(productRef, persisted);
    transaction.create(receiptRef, {
      action: "product_updated", entityType: "product", entityId: productId, storeId,
      performedBy: {uid, role: text(user.role)}, requestHash,
      before: {cod: normalizeCod(current.cod)}, after: {cod: newCod},
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return {success: true, productId, replayed: false};
  });
});

module.exports = {updateProduct};


module.exports.createPilotHandlers=(p,scope)=>require("./pilotProductAdapter")(updateProduct,pilotContexts,p,scope);
