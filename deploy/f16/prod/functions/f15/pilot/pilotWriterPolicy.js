"use strict";
const {HttpsError}=require("firebase-functions/v2/https");
const {Timestamp,FieldValue}=require("firebase-admin/firestore");
const crypto=require("node:crypto"),{isDeepStrictEqual}=require("node:util");
const CONTRACT="pilot-simple-writer-1",compositions=new WeakSet();
const fail=r=>{throw new HttpsError("failed-precondition",r,{reason:r});};
const hash=v=>crypto.createHash("sha256").update(JSON.stringify(v)).digest("hex");
function environment(db){
 if(/^demo-/.test(db.projectId||"")) {
  if(process.env.GCLOUD_PROJECT!==db.projectId||!/^(127\.0\.0\.1|localhost):\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST||""))fail("pilot-demo-loopback-required");
  require("../products/productVariantsC1").localMutationSupport.environment(db);return;
 }
 try{require("./pharmacyProductionTarget").productionRuntime(db);}catch(_){fail("pilot-production-target-not-admitted");}
}
function scopeTarget(db,storeId,mutation=false){
 environment(db);if(/^demo-/.test(db.projectId))return;
 try{require("./pharmacyProductionTarget")[mutation?"writes":"store"](db,storeId);}catch(_){fail("pilot-production-scope-or-writes-disabled");}
}
const ref=(db,storeId)=>db.collection("pilotWriterPolicy").doc(storeId);
function valid(p,db,storeId){return p?.contract===CONTRACT&&p.projectId===db.projectId&&p.storeId===storeId&&p.schemaVersion===1&&
 ["preparing","protected","paused"].includes(p.state)&&Number.isSafeInteger(p.epoch)&&p.epoch>0&&
 p.changedAt instanceof Timestamp&&typeof p.changedBy==="string"&&!!p.changedBy&&typeof p.transitionId==="string"&&!!p.transitionId&&
 (/^demo-/.test(db.projectId)||(require('./pharmacyProductionTarget').isAllowedStore(storeId)&&
  p.releaseSha256===process.env.F10_PILOT_RELEASE_SHA256&&/^[a-f0-9]{64}$/.test(p.cutoverAuditId||'')));}
async function protectedPolicy(tx,db,storeId,expected,kind){
 scopeTarget(db,storeId);
 const p=(await tx.get(ref(db,storeId))).data();if(!valid(p,db,storeId)||p.state!=="protected")fail("pilot-writer-not-protected");
 const store=(await tx.get(db.collection("stores").doc(storeId))).data();
 if(store?.pilotSimpleWriterContract!==CONTRACT)fail("pilot-permanent-marker-required");
 // Existing receivables may be settled after commercial access ends; this
 // does not authorize a new sale, stock movement or manual cash operation.
 if(kind!=='debt'&&!require("../products/simpleProductCommercialAccess").hasCommercialAccess(store))fail("pilot-commercial-access-denied");
 if(expected!==undefined&&expected!==p.epoch)fail("pilot-writer-epoch-conflict");return p;
}
async function legacyAllowed(tx,db,storeId){
 if(db.projectId==='store-connect-app'&&!require('./pharmacyProductionTarget').isProductionStore(storeId))return;
 const store=(await tx.get(db.collection("stores").doc(storeId))).data();
 if(store&&Object.hasOwn(store,"pilotSimpleWriterContract"))fail("pilot-writer-contract-required");
 const s=await tx.get(ref(db,storeId));if(!s.exists)return;
 const p=s.data(),preparing= /^demo-/.test(db.projectId)?valid(p,db,storeId):
  p?.projectId===db.projectId&&p.storeId===storeId&&p.schemaVersion===1&&p.contract===CONTRACT&&
  Number.isSafeInteger(p.epoch)&&p.epoch>0&&p.changedAt instanceof Timestamp&&typeof p.changedBy==='string'&&
  typeof p.transitionId==='string'&&/^[a-f0-9]{64}$/.test(p.releaseSha256||'')&&/^[a-f0-9]{64}$/.test(p.cutoverAuditId||'');
 if(!preparing||p.state!=="preparing")fail("pilot-writer-contract-required");
}
const evidenceFlags=["clientInventoryReviewed","clientsUpdated","oldTabsClosed","readOnlyReconciliationComplete",
 "adminEndpointsReviewed","fiscalBoundaryReviewed","instantReady","deferredReady","receivablesReady","cashReady","offlineReady","splitReady"];
async function transition(db,raw){
 environment(db);const keys=["actorUid","storeId","requestId","expectedEpoch","state","evidenceId"];
 if(!raw||Object.keys(raw).sort().join()!==keys.sort().join())fail("pilot-invalid-transition");
 const c=Object.freeze({...raw});for(const k of ["actorUid","storeId","requestId","evidenceId"])if(typeof c[k]!=="string"||!/^[A-Za-z0-9_-]{1,128}$/.test(c[k]))fail("pilot-invalid-id");
 scopeTarget(db,c.storeId,c.state==='protected');
 if(!Number.isSafeInteger(c.expectedEpoch)||c.expectedEpoch<0||c.expectedEpoch>=Number.MAX_SAFE_INTEGER||!["preparing","protected","paused"].includes(c.state))fail("pilot-invalid-transition");
 return db.runTransaction(async tx=>{
  const operator=(await tx.get(db.collection("pilotWriterOperators").doc(c.actorUid))).data();
  if(operator?.enabled!==true||operator.projectId!==db.projectId||!operator.storeIds?.includes(c.storeId))fail("pilot-operator-denied");
  const storeSnapshot=await tx.get(db.collection("stores").doc(c.storeId));
  if(!storeSnapshot.exists)fail("pilot-store-absent");
  const proof=db.collection("pilotWriterAudit").doc(hash([c.storeId,c.requestId])),old=await tx.get(proof),current=await tx.get(ref(db,c.storeId));
  if(old.exists){if(!isDeepStrictEqual(old.data().command,c))fail("pilot-transition-identity-conflict");return {...old.data().result,replayed:true};}
  const before=current.exists?current.data():null;if(before&&!valid(before,db,c.storeId))fail("pilot-invalid-policy");
  if(!before&&Object.hasOwn(storeSnapshot.data(),"pilotSimpleWriterContract"))fail("pilot-marker-without-control");
  if((before?.epoch??0)!==c.expectedEpoch)fail("pilot-transition-cas-conflict");
  const next=!before?["preparing"]:({preparing:["protected"],protected:["paused"],paused:["protected"]}[before.state]);
  if(!next.includes(c.state))fail("pilot-invalid-state-transition");
  let evidence=null;
  if(c.state==="protected"){
   evidence=(await tx.get(db.collection("pilotWriterEvidence").doc(c.evidenceId))).data();
   if(!validEvidence(evidence,db,c,operator)||evidence.projectId!==db.projectId||evidence.storeId!==c.storeId||
    evidence.expectedEpoch!==c.expectedEpoch||evidence.reviewedBy!==c.actorUid||evidence.pendingUnknownCount!==0||evidence.pendingOfflineCount!==0||
    !evidenceFlags.every(k=>evidence[k]===true)||! /^[a-f0-9]{64}$/.test(evidence.rulesHash||"")||! /^[a-f0-9]{64}$/.test(evidence.clientHash||""))fail("pilot-cutover-evidence-incomplete");
  }
  const epoch=c.expectedEpoch+1,result={contract:CONTRACT,state:c.state,epoch,replayed:false};
  tx.set(ref(db,c.storeId),{schemaVersion:1,contract:CONTRACT,projectId:db.projectId,storeId:c.storeId,state:c.state,epoch,
   changedBy:c.actorUid,changedAt:FieldValue.serverTimestamp(),transitionId:c.requestId,
   ...(!/^demo-/.test(db.projectId)?{releaseSha256:process.env.F10_PILOT_RELEASE_SHA256,cutoverAuditId:proof.id}:{})});
  if(c.state==="protected")tx.update(storeSnapshot.ref,{pilotSimpleWriterContract:CONTRACT});
  tx.create(proof,{command:c,before,result,evidenceSnapshot:evidence,createdAt:FieldValue.serverTimestamp()});return result;
 });
}
function composition(db,envelope,kind){
 environment(db);
 if(!envelope||Object.keys(envelope).sort().join()!=="command,contract,policyEpoch"||envelope.contract!==CONTRACT||
  !Number.isSafeInteger(envelope.policyEpoch)||envelope.policyEpoch<1||!envelope.command||typeof envelope.command!=="object")fail("pilot-invalid-envelope");
 scopeTarget(db,envelope.command.scope?.storeId);
 const epoch=envelope.policyEpoch;
 const result=Object.freeze({destination:()=>environment(db),makeAdmission:(_db,uid,input)=>{
  if(_db!==db||input.scope.uid!==uid)fail("pilot-composition-scope-conflict");
  const frozenHash=hash(input),family=["instant","deferred","offline","split"].includes(kind)?"sale":"mutation";
  return async(tx,storeId)=>{
   scopeTarget(db,storeId,true);
   await protectedPolicy(tx,db,storeId,epoch,kind);
   // Do not trust client markers or even a simple-looking parent document.
   // Every real product and structural descendant is checked in this txn.
   for(const item of input.items??[]){
    const product=db.collection("stores").doc(storeId).collection("products").doc(item.productId),s=await tx.get(product),d=s.data();
    if(!s.exists||Object.hasOwn(item,"variantId")||["productId","variantId","attributes","attributeDefinitions"].some(k=>Object.hasOwn(d,k))||
      (Object.hasOwn(d,"productKind")&&d.productKind!=="simple")||
      (Object.hasOwn(d,"variantSchemaVersion")&&d.variantSchemaVersion!==1))fail("pilot-real-product-not-simple");
    for(const collection of ["variants","variantCombinations"])
     if(!(await tx.get(product.collection(collection).limit(1))).empty)fail("pilot-variant-descendants-not-simple");
   }
   const identity=db.collection("stores").doc(storeId).collection("auditLogs").doc("pilot-identity-"+hash([family,input.saleId??input.requestId]));
   const previous=await tx.get(identity);
   if(previous.exists)fail("pilot-identity-already-reserved");
   return ()=>tx.create(identity,{contract:CONTRACT,kind,commandHash:frozenHash,actorUid:uid,requestId:input.requestId,createdAt:FieldValue.serverTimestamp()});
  };
 }});compositions.add(result);return result;
}
function trusted(value){if(!compositions.has(value))throw new TypeError("Trusted local pilot composition required");return value;}
function validEvidence(e,db,c,operator){
 if(/^demo-/.test(db.projectId))return e?.authority==='synthetic-local-only';
 const sha=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v),now=Date.now();
 return e?.authority==='owner-reviewed-web-cutover-1'&&e.platform==='web-only'&&
  e.androidExcluded===true&&e.allLegacyClientsClosed===true&&e.localQueuesVerified===true&&e.firestorePendingWritesVerified===true&&
  e.reviewedAt instanceof Timestamp&&e.validUntil instanceof Timestamp&&e.reviewedAt.toMillis()<=now&&
  e.validUntil.toMillis()>now&&e.validUntil.toMillis()-e.reviewedAt.toMillis()<=86400000&&
  e.releaseSha256===process.env.F10_PILOT_RELEASE_SHA256&&operator.releaseSha256===e.releaseSha256&&
  sha(e.inventorySha256)&&sha(e.pendingOperationsSha256)&&sha(e.endpointsSha256)&&
  Array.isArray(e.clients)&&e.clients.length>0&&e.clients.every(client=>
   typeof client.clientId==='string'&&client.clientId.length>0&&client.platform==='web'&&
   client.bundleSha256===e.clientHash&&client.pendingCount===0&&client.oldTabsClosed===true&&sha(client.queueInspectionSha256));
}
module.exports={CONTRACT,environment,ref,valid,protectedPolicy,legacyAllowed,transition,composition,trusted,evidenceFlags,validEvidence,
 assertNewEffects:(db,storeId)=>scopeTarget(db,storeId,true),assertTarget:(db,storeId)=>scopeTarget(db,storeId)};
