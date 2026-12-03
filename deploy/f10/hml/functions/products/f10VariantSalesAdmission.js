"use strict";
// Independent permission for the existing online variant-only checkout.
// Legacy/simple writers, catalogue epochs and old commands are not migrated.
const {HttpsError}=require("firebase-functions/v2/https");
const {Timestamp,FieldValue}=require("firebase-admin/firestore");
const {createHash}=require("node:crypto"),{isDeepStrictEqual}=require("node:util");
const catalog=require("./f10CatalogAdmission");
const STORE="MKbZSI6ncHYZAEmFvCv9",AMINAH_STORE="yeq1EoG6PNUseAEojwa8",CONTRACT="f10-variant-sales-online-1";
const fail=r=>{throw new HttpsError("failed-precondition",r,{reason:r});};
function environment(db,storeId){
 catalog.environment(db);
 const admittedStore=db.projectId==="store-connect-hml"?require("../pilot/pharmacyProductionTarget").isAllowedStore(storeId):storeId===STORE&&process.env.F10_VARIANT_SALES_STORE_ID===STORE||
  storeId===AMINAH_STORE&&process.env.F10_VARIANT_SALES_AMINAH_STORE_ID===AMINAH_STORE;
 if(!admittedStore||process.env.F10_VARIANT_SALES_WRITES!=="enabled"||
    !/^[a-f0-9]{64}$/.test(process.env.F10_VARIANT_SALES_RELEASE_SHA256||""))fail("variant-sales-not-admitted");
}
async function authorize(tx,db,storeId,expectedEpoch){
 environment(db,storeId);
 const control=await catalog.authorize(tx,db,storeId),sales=control.variantSales;
 if(sales?.contract!==CONTRACT||sales.state!=="enabled"||sales.platform!=="web-online"||
    sales.catalogEpoch!==control.epoch||!Number.isSafeInteger(sales.epoch)||sales.epoch<=control.epoch||
    expectedEpoch!==undefined&&sales.epoch!==expectedEpoch||
    sales.releaseSha256!==process.env.F10_VARIANT_SALES_RELEASE_SHA256||
    sales.rulesSha256!==process.env.F10_CATALOG_RULES_SHA256||
    !(sales.changedAt instanceof Timestamp)||typeof sales.changedBy!=="string"||!sales.changedBy||
    typeof sales.transitionId!=="string"||!sales.transitionId)fail("variant-sales-not-admitted");
 return{contract:"f10-independent-online-1",epoch:sales.epoch};
}
async function transition(db,raw){
 const keys="actorUid,expectedCatalogEpoch,expectedSalesEpoch,reason,releaseSha256,requestId,state,storeId";
 if(!raw||Object.keys(raw).sort().join(",")!==keys)fail("variant-sales-invalid-transition");
 const c=Object.freeze({...raw});environment(db,c.storeId);
 for(const key of ["actorUid","requestId","storeId"])if(typeof c[key]!=="string"||!/^[A-Za-z0-9_-]{1,128}$/.test(c[key]))fail("variant-sales-invalid-id");
 if(c.state!=="enabled"||c.expectedCatalogEpoch!==1||c.expectedSalesEpoch!==0||
    c.releaseSha256!==process.env.F10_VARIANT_SALES_RELEASE_SHA256||typeof c.reason!=="string"||!c.reason.trim()||c.reason.length>1024)fail("variant-sales-invalid-transition");
 return db.runTransaction(async tx=>{
  const operator=(await tx.get(db.collection("f10AdmissionOperators").doc(c.actorUid))).data();
  if(operator?.enabled!==true||operator.projectId!==db.projectId||!operator.storeIds?.includes(c.storeId)||
     operator.releaseSha256!==process.env.F10_PILOT_RELEASE_SHA256)fail("variant-sales-operator-denied");
  const audit=db.collection("f10AdmissionAudit").doc(createHash("sha256").update(JSON.stringify([c.storeId,c.requestId])).digest("hex"));
  const prior=await tx.get(audit);
  if(prior.exists){if(!isDeepStrictEqual(prior.data().command,c))fail("variant-sales-identity-conflict");return{...prior.data().result,replayed:true};}
  const control=await catalog.authorize(tx,db,c.storeId);
  if(control.epoch!==c.expectedCatalogEpoch||Object.hasOwn(control,"variantSales"))fail("variant-sales-epoch-conflict");
  const epoch=control.epoch+1,result={contract:CONTRACT,state:"enabled",epoch,catalogEpoch:control.epoch,replayed:false};
  tx.update(db.collection("f10Admission").doc(c.storeId),{variantSales:{contract:CONTRACT,state:"enabled",epoch,
   catalogEpoch:control.epoch,platform:"web-online",releaseSha256:c.releaseSha256,
   rulesSha256:process.env.F10_CATALOG_RULES_SHA256,changedBy:c.actorUid,transitionId:c.requestId,changedAt:FieldValue.serverTimestamp()}});
  tx.create(audit,{command:c,before:{catalogEpoch:control.epoch,variantSales:null},result,createdAt:FieldValue.serverTimestamp()});
  return result;
 },{maxAttempts:1});
}
module.exports={STORE,AMINAH_STORE,CONTRACT,environment,authorize,transition};
