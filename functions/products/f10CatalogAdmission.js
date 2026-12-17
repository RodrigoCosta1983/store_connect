"use strict";
// Catalogue-only admission. It neither migrates legacy writers nor admits sales.
const {HttpsError}=require("firebase-functions/v2/https");
const {Timestamp,FieldValue}=require("firebase-admin/firestore");
const {createHash}=require("node:crypto");
const {isDeepStrictEqual}=require("node:util");
const target=require("../pilot/pharmacyProductionTarget");
const commercial=require("./simpleProductCommercialAccess");
const CONTRACT="f10-catalog-online-1",MODE="catalog-only";
const fail=r=>{throw new HttpsError("failed-precondition",r,{reason:r});};
const sha=v=>typeof v==="string"&&/^[a-f0-9]{64}$/.test(v);
function environment(db){
 target.productionRuntime(db);
 if(process.env.F10_CATALOG_WRITES!=="enabled"||!sha(process.env.F10_CATALOG_RULES_SHA256)||
    !sha(process.env.F10_CATALOG_RELEASE_SHA256))fail("f10-catalog-runtime-disabled");
}
function valid(control,db,storeId){
 return control?.contract==="f10-independent-online-1"&&control.contractVersion===1&&
  control.projectId===db.projectId&&control.storeId===storeId&&control.mode===MODE&&
  control.catalogContract===CONTRACT&&control.state==="enabled"&&
  Number.isSafeInteger(control.epoch)&&control.epoch>0&&control.changedAt instanceof Timestamp&&
  typeof control.changedBy==="string"&&!!control.changedBy&&typeof control.transitionId==="string"&&!!control.transitionId&&
  control.pilotWriterEpoch===null&&control.catalogRulesSha256===process.env.F10_CATALOG_RULES_SHA256&&
  control.catalogReleaseSha256===process.env.F10_CATALOG_RELEASE_SHA256;
}
async function authorize(tx,db,storeId,expectedEpoch){
 environment(db);target.store(db,storeId);
 const control=(await tx.get(db.collection("f10Admission").doc(storeId))).data();
 if(!valid(control,db,storeId)||expectedEpoch!==undefined&&control.epoch!==expectedEpoch)fail("f10-catalog-admission-denied");
 const store=(await tx.get(db.collection("stores").doc(storeId))).data();
 if(!store||!commercial.hasCommercialAccess(store))fail("f10-catalog-commercial-access-denied");
 return control;
}
function admission(db,token){
 if(!token||token.contract!=="f10-independent-online-1"||!Number.isSafeInteger(token.epoch)||token.epoch<1)fail("f10-catalog-token-required");
 const epoch=token.epoch;
 return(tx,storeId)=>authorize(tx,db,storeId,epoch);
}
// Trusted administrative transition only; never exposed to an app caller.
async function transition(db,raw){
 environment(db);
 const keys="actorUid,catalogReleaseSha256,catalogRulesSha256,expectedEpoch,reason,requestId,state,storeId";
 if(!raw||Object.keys(raw).sort().join(",")!==keys)fail("f10-catalog-invalid-transition");
 const c=Object.freeze({...raw});
 for(const key of ["actorUid","requestId","storeId"])if(typeof c[key]!=="string"||!/^[A-Za-z0-9_-]{1,128}$/.test(c[key]))fail("f10-catalog-invalid-id");
 target.store(db,c.storeId);
 if(c.state!=="enabled"||c.expectedEpoch!==0||typeof c.reason!=="string"||!c.reason.trim()||c.reason.length>1024||
    c.catalogRulesSha256!==process.env.F10_CATALOG_RULES_SHA256||c.catalogReleaseSha256!==process.env.F10_CATALOG_RELEASE_SHA256)fail("f10-catalog-invalid-transition");
 return db.runTransaction(async tx=>{
  const operator=(await tx.get(db.collection("f10AdmissionOperators").doc(c.actorUid))).data();
  if(operator?.enabled!==true||operator.projectId!==db.projectId||!operator.storeIds?.includes(c.storeId)||
     operator.releaseSha256!==process.env.F10_PILOT_RELEASE_SHA256)fail("f10-catalog-operator-denied");
  const store=(await tx.get(db.collection("stores").doc(c.storeId))).data();
  if(!store||!commercial.hasCommercialAccess(store))fail("f10-catalog-commercial-access-denied");
  const audit=db.collection("f10AdmissionAudit").doc(createHash("sha256").update(JSON.stringify([c.storeId,c.requestId])).digest("hex"));
  const prior=await tx.get(audit),ref=db.collection("f10Admission").doc(c.storeId),current=await tx.get(ref);
  if(prior.exists){if(!isDeepStrictEqual(prior.data().command,c))fail("f10-catalog-identity-conflict");return{...prior.data().result,replayed:true};}
  if(current.exists)fail("f10-catalog-control-already-exists");
  const policy=await tx.get(db.collection("pilotWriterPolicy").doc(c.storeId));
  if(policy.exists||Object.hasOwn(store,"pilotSimpleWriterContract"))fail("f10-catalog-existing-writer-control");
  const result={contract:CONTRACT,state:"enabled",epoch:1,mode:MODE,replayed:false};
  tx.create(ref,{contract:"f10-independent-online-1",contractVersion:1,projectId:db.projectId,storeId:c.storeId,
   state:"enabled",epoch:1,mode:MODE,catalogContract:CONTRACT,pilotWriterEpoch:null,
   catalogRulesSha256:c.catalogRulesSha256,catalogReleaseSha256:c.catalogReleaseSha256,
   changedBy:c.actorUid,transitionId:c.requestId,changedAt:FieldValue.serverTimestamp()});
  tx.create(audit,{command:c,before:null,result,createdAt:FieldValue.serverTimestamp()});
  return result;
 },{maxAttempts:1});
}
module.exports={CONTRACT,MODE,environment,valid,authorize,admission,transition};
