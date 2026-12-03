"use strict";
const {HttpsError, onCall} = require("firebase-functions/v2/https");
const {Timestamp, FieldValue} = require("firebase-admin/firestore");
const admin = require("firebase-admin");
const {createHash} = require("node:crypto");
const {isDeepStrictEqual} = require("node:util");
const CONTRACT = "f10-independent-online-1";
const STATES = ["disabled", "enabled", "draining"];
const fail = reason => { throw new HttpsError("failed-precondition", reason, {reason}); };
const ref = (db, storeId) => db.collection("f10Admission").doc(storeId);
function environment(db, mutation = false) {
  if(db.projectId==="store-connect-hml"&&process.env.F10_ANDROID_HML_CANDIDATE==="enabled"){
    require("../pilot/pharmacyProductionTarget").productionRuntime(db);
    if(mutation&&process.env.F10_INDEPENDENT_WRITES!=="enabled")fail("f10-independent-writes-disabled");return;
  }
  const emulator = process.env.FIRESTORE_EMULATOR_HOST;
  if (/^demo-/.test(db.projectId || "")) {
    if (!/^(127\.0\.0\.1|localhost):\d+$/.test(emulator || "") || process.env.GCLOUD_PROJECT !== db.projectId) fail("f10-demo-loopback-required");
    require("./productVariantsC1").localMutationSupport.environment(db);
    return;
  }
  if (!["store-connect-app", "store-connect-hml"].includes(db.projectId) ||
      process.env.GCLOUD_PROJECT !== db.projectId || emulator ||
      process.env.FUNCTIONS_EMULATOR === "true" || process.env.FIREBASE_DEBUG_MODE === "true" ||
      process.env.FIREBASE_AUTH_EMULATOR_HOST ||
      process.env.F10_INDEPENDENT_PROJECT !== db.projectId) fail("f10-independent-environment-disabled");
  if (mutation && process.env.F10_INDEPENDENT_WRITES !== "enabled") fail("f10-independent-writes-disabled");
}
function validControl(data, db, storeId) {
  return !!data && data.contract === CONTRACT && data.contractVersion === 1 &&
    data.projectId === db.projectId && data.storeId === storeId && STATES.includes(data.state) &&
    Number.isSafeInteger(data.epoch) && data.epoch > 0 && data.changedAt instanceof Timestamp &&
    typeof data.changedBy === "string" && !!data.changedBy && typeof data.transitionId === "string" && !!data.transitionId;
}
function token(value) {
  if (!value || Object.keys(value).sort().join(",") !== "contract,epoch" ||
      value.contract !== CONTRACT || !Number.isSafeInteger(value.epoch) || value.epoch < 1) fail("f10-independent-token-required");
  return {contract: CONTRACT, epoch: value.epoch};
}
async function read(tx, db, storeId) {
  const s = await tx.get(ref(db, storeId));
  if (!validControl(s.data(), db, storeId)) fail("f10-control-unavailable");
  return s.data();
}
function admission(db, value) {
  const expected = token(value); // immutable epoch captured before retries
  let protectionEpoch;
  return async (tx, storeId) => {
    environment(db, true);
    require('../pilot/pilotWriterPolicy').assertNewEffects(db,storeId);
    const control = await read(tx, db, storeId);
    if (control.mode === "catalog-only") fail("f10-catalog-does-not-admit-sales");
    if (control.state !== "enabled") fail("f10-new-operations-blocked");
    if (control.epoch !== expected.epoch) fail("f10-epoch-conflict");
    const protection=await require("../pilot/pilotWriterPolicy").protectedPolicy(tx,db,storeId);
    if(control.pilotWriterEpoch!==protection.epoch)fail("f10-protection-binding-stale");
    if(protectionEpoch!==undefined&&protectionEpoch!==protection.epoch)fail("f10-pilot-protection-epoch-conflict");
    protectionEpoch=protection.epoch;
    return control;
  };
}
function id(s) { if (typeof s !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(s)) fail("f10-invalid-id"); return s; }
// Trusted administrative procedure, NOT exported as a callable. No app role
// can create its operator record. Registry and transitions are backend-only.
async function transition(db, command) {
  environment(db, true);
  if (!command || Object.keys(command).sort().join(",") !== "actorUid,evidenceHash,expectedEpoch,reason,requestId,state,storeId") fail("f10-invalid-transition");
  command = Object.freeze({...command});
  const {actorUid, storeId, requestId, expectedEpoch, state, reason, evidenceHash} = command;
  require('../pilot/pilotWriterPolicy').assertTarget(db,storeId);
  id(actorUid); id(storeId); id(requestId);
  if (!STATES.includes(state) || !Number.isSafeInteger(expectedEpoch) || expectedEpoch < 0 ||
      expectedEpoch >= Number.MAX_SAFE_INTEGER || typeof reason !== "string" || !reason.trim() || reason.length > 1024 ||
      !/^[a-f0-9]{64}$/.test(evidenceHash)) fail("f10-invalid-transition");
  return db.runTransaction(async tx => {
    const operator = (await tx.get(db.collection("f10AdmissionOperators").doc(actorUid))).data();
    if (!operator || operator.enabled !== true || operator.projectId !== db.projectId ||
        !Array.isArray(operator.storeIds) || !operator.storeIds.includes(storeId)) fail("f10-operator-denied");
    if (!(await tx.get(db.collection("stores").doc(storeId))).exists) fail("f10-store-absent");
    const auditRef = db.collection("f10AdmissionAudit").doc(createHash("sha256").update(JSON.stringify([storeId, requestId])).digest("hex"));
    const audit = await tx.get(auditRef), current = await tx.get(ref(db, storeId));
    if (audit.exists) {
      if (!isDeepStrictEqual(audit.data().command, command)) fail("f10-transition-identity-conflict");
      return {...audit.data().result, replayed: true};
    }
    const before = current.exists ? current.data() : null;
    if (before?.mode === "catalog-only") fail("f10-catalog-requires-explicit-upgrade");
    if (before && !validControl(before, db, storeId)) fail("f10-invalid-control");
    if ((before?.epoch ?? 0) !== expectedEpoch) fail("f10-transition-cas-conflict");
    const allowed = !before ? state === "disabled" : ({disabled:["enabled"],enabled:["draining"],draining:["disabled"]}[before.state]).includes(state);
    if (!allowed) fail("f10-invalid-state-transition");
    // Evidence is immutable and owned by the trusted operator, not app input.
    let pilotWriterEpoch = null;
    if (state === "enabled") {
      pilotWriterEpoch=(await require("../pilot/pilotWriterPolicy").protectedPolicy(tx,db,storeId)).epoch;
      const evidence = (await tx.get(db.collection("f10AdmissionEvidence").doc(evidenceHash))).data();
      if (!evidence || evidence.projectId !== db.projectId || evidence.storeId !== storeId || evidence.contract !== CONTRACT ||
          evidence.reviewedBy !== actorUid || evidence.expectedEpoch !== expectedEpoch ||
          evidence.unresolvedOperations !== 0 || !["legacyStockProtected", "legacyEndpointsReviewed", "directSalesProtected", "appCheckValidated"]
            .every(k => evidence[k] === true)) fail("f10-evidence-incomplete");
      if(!/^demo-/.test(db.projectId)) {
        const now=Date.now();
        if(evidence.authority!=='owner-reviewed-f10-admission-1'||evidence.releaseSha256!==process.env.F10_PILOT_RELEASE_SHA256||
          operator.releaseSha256!==evidence.releaseSha256||evidence.pilotWriterEpoch!==pilotWriterEpoch||
          !(evidence.reviewedAt instanceof Timestamp)||!(evidence.validUntil instanceof Timestamp)||
          evidence.reviewedAt.toMillis()>now||evidence.validUntil.toMillis()<=now||
          evidence.validUntil.toMillis()-evidence.reviewedAt.toMillis()>86400000)fail('f10-production-evidence-incomplete');
      }
    }
    const epoch = expectedEpoch + 1, result = {contract: CONTRACT, state, epoch, replayed: false};
    tx.set(ref(db, storeId), {contract: CONTRACT, contractVersion:1, projectId:db.projectId, storeId,
      state, epoch, pilotWriterEpoch, changedBy:actorUid, transitionId:requestId, changedAt:FieldValue.serverTimestamp()});
    tx.create(auditRef, {command, before, result, createdAt:FieldValue.serverTimestamp()});
    return result;
  });
}
async function capabilities(db, request) {
  environment(db);
  const core = require("./productVariantsC1").localMutationSupport;
  const scope = core.scopeOf(request.data?.scope);
  return db.runTransaction(async tx => {
    const store = await core.authorize(tx, db, request.auth, scope);
    const s = await tx.get(ref(db, store.id)), control = s.data();
    const valid = validControl(control, db, store.id);
    if(require("./f10AndroidOnlineAdmission").platform(db,request)==="android-online"){
      const admission=await require("./f10AndroidOnlineAdmission").authorize(tx,db,store.id);
      return {scope,available:true,state:"enabled",mode:"catalog-only",platform:"android-online",f10Admission:admission,
        variantSales:{available:true,admission,unified:{available:true,admission,features:["mixed","split","deferred"]}},operations:["registration","management","online-single-payment","online-split-payment"]};
    }
    if (control?.mode === "catalog-only") {
      let available=false;
      try { await require("./f10CatalogAdmission").authorize(tx,db,store.id); available=true; } catch (_) { /* catalogue stays closed */ }
      let variantSales=null;
      try{variantSales=await require("./f10VariantSalesAdmission").authorize(tx,db,store.id);}catch(_){/* independent sales remain closed */}
      let unified=null;try{unified=await require("./f10UnifiedSalesAdmission").authorize(tx,db,store.id);}catch(_){/* unified operations remain closed */}
      return {scope,available,state:available?"enabled":"disabled",mode:"catalog-only",
        f10Admission:valid?{contract:CONTRACT,epoch:control.epoch}:null,
        variantSales:{available:variantSales!==null,admission:variantSales,unified:{available:unified!==null,admission:unified,features:unified?["mixed","split","deferred"]:[]}},
        operations:["registration","management",...(variantSales?["online-single-payment","online-split-payment"]:[])]};
    }
    let writes = false; try { environment(db, true); require('../pilot/pilotWriterPolicy').assertNewEffects(db,store.id); writes = true; } catch (_) { /* read stays available */ }
    let protectedStore=false;
    try {const p=await require("../pilot/pilotWriterPolicy").protectedPolicy(tx,db,store.id);protectedStore=control?.pilotWriterEpoch===p.epoch;}catch(_){/* new effects remain disabled */}
    return {scope, available:valid && control.state === "enabled" && writes && protectedStore, state:valid ? control.state : "disabled",
      f10Admission:valid ? {contract:CONTRACT,epoch:control.epoch} : null,
      operations:["registration", "management", "online-single-payment", "online-split-payment"]};
  });
}
module.exports = {CONTRACT, ref, environment, validControl, token, read, admission, transition, capabilities,
  getF10CapabilitiesV1:onCall({region:"us-central1",enforceAppCheck:true},r=>capabilities(admin.firestore(),r))};
