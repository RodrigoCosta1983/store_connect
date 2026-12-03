"use strict";
const {HttpsError}=require("firebase-functions/v2/https");
const {Timestamp,FieldValue}=require("firebase-admin/firestore");
const {createHash}=require("node:crypto"),{isDeepStrictEqual}=require("node:util");
const previous=require("./f10VariantSalesAdmission"),writers=require("../sales/storeWriterAdmission");
const CONTRACT="f10-unified-web-sale-1",FEATURES=Object.freeze(["mixed","split","deferred"]);
const fail=r=>{throw new HttpsError("failed-precondition",r,{reason:r});};
function environment(db,storeId){previous.environment(db,storeId);
 const admittedStore=db.projectId==="store-connect-hml"?require("../pilot/pharmacyProductionTarget").isAllowedStore(storeId):storeId===previous.STORE&&process.env.F10_UNIFIED_SALES_STORE_ID===previous.STORE||
  storeId===previous.AMINAH_STORE&&process.env.F10_UNIFIED_SALES_AMINAH_STORE_ID===previous.AMINAH_STORE;
 if(process.env.F10_UNIFIED_SALES_WRITES!=="enabled"||!admittedStore||!/^[a-f0-9]{64}$/.test(process.env.F10_UNIFIED_SALES_RELEASE_SHA256||""))fail("unified-sales-not-admitted");}
async function authorize(tx,db,storeId,expectedEpoch){
 environment(db,storeId);const old=await previous.authorize(tx,db,storeId);
 const current=(await tx.get(db.collection("f10Admission").doc(storeId))).data(),u=current.variantSales?.unified;
 const writer=(await tx.get(writers.controlRef(db,storeId))).data();
 if(u?.contract!==CONTRACT||u.state!=="enabled"||u.epoch!==old.epoch+1||u.variantSalesEpoch!==old.epoch||
    expectedEpoch!==undefined&&u.epoch!==expectedEpoch||u.releaseSha256!==process.env.F10_UNIFIED_SALES_RELEASE_SHA256||
    u.rulesSha256!==process.env.F10_CATALOG_RULES_SHA256||!isDeepStrictEqual(u.features,FEATURES)||
    !(u.changedAt instanceof Timestamp)||typeof u.changedBy!=="string"||!u.changedBy||typeof u.transitionId!=="string"||!u.transitionId||
    !writers.validControl(writer)||!["legacy","authoritative"].includes(writer.mode)||writer.epoch!==u.writerEpoch)fail("unified-sales-not-admitted");
 return{contract:"f10-independent-online-1",epoch:u.epoch};
}
async function transition(db,raw){
 const keys="actorUid,expectedSalesEpoch,expectedWriterEpoch,reason,releaseSha256,requestId,storeId";
 if(!raw||Object.keys(raw).sort().join(",")!==keys)fail("unified-invalid-transition");
 const c=Object.freeze({...raw});environment(db,c.storeId);
 for(const key of ["actorUid","requestId","storeId"])if(typeof c[key]!=="string"||!/^[A-Za-z0-9_-]{1,128}$/.test(c[key]))fail("unified-invalid-id");
 if(c.expectedSalesEpoch!==2||!Number.isSafeInteger(c.expectedWriterEpoch)||c.expectedWriterEpoch<1||
 c.releaseSha256!==process.env.F10_UNIFIED_SALES_RELEASE_SHA256||typeof c.reason!=="string"||!c.reason.trim()||c.reason.length>1024)fail("unified-invalid-transition");
 return db.runTransaction(async tx=>{
  const op=(await tx.get(db.collection("f10AdmissionOperators").doc(c.actorUid))).data();
  if(op?.enabled!==true||op.projectId!==db.projectId||!op.storeIds?.includes(c.storeId)||op.releaseSha256!==process.env.F10_PILOT_RELEASE_SHA256)fail("unified-operator-denied");
  const audit=db.collection("f10AdmissionAudit").doc(createHash("sha256").update(JSON.stringify([c.storeId,c.requestId])).digest("hex")),prior=await tx.get(audit);
  if(prior.exists){if(!isDeepStrictEqual(prior.data().command,c))fail("unified-identity-conflict");return{...prior.data().result,replayed:true};}
  const sales=await previous.authorize(tx,db,c.storeId,c.expectedSalesEpoch),ref=db.collection("f10Admission").doc(c.storeId),control=(await tx.get(ref)).data();
  const writer=(await tx.get(writers.controlRef(db,c.storeId))).data();
  if(control.variantSales.unified||!writers.validControl(writer)||!["legacy","authoritative"].includes(writer.mode)||writer.epoch!==c.expectedWriterEpoch)fail("unified-control-conflict");
  const result={contract:CONTRACT,state:"enabled",epoch:sales.epoch+1,features:FEATURES,replayed:false};
  tx.update(ref,{"variantSales.unified":{contract:CONTRACT,state:"enabled",epoch:result.epoch,variantSalesEpoch:sales.epoch,writerEpoch:writer.epoch,
    features:FEATURES,releaseSha256:c.releaseSha256,rulesSha256:process.env.F10_CATALOG_RULES_SHA256,changedBy:c.actorUid,transitionId:c.requestId,changedAt:FieldValue.serverTimestamp()}});
  tx.create(audit,{command:c,before:{variantSalesEpoch:sales.epoch,writerEpoch:writer.epoch},result,createdAt:FieldValue.serverTimestamp()});return result;
 },{maxAttempts:1});
}
module.exports={CONTRACT,FEATURES,environment,authorize,transition};
