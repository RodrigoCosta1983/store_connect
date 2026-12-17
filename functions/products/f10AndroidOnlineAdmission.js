"use strict";
// Extension of the published unified contract, not a second sales protocol.
const {HttpsError}=require("firebase-functions/v2/https");
const {Timestamp,FieldValue}=require("firebase-admin/firestore");
const {createHash}=require("node:crypto"),{isDeepStrictEqual}=require("node:util");
const CONTRACT="f10-android-online-1",APPLICATION_ID="com.storeeconnect.app";
const APPS=Object.freeze({"store-connect-app":{web:"1:294766590074:web:fbe25231b8ef11d8afe3c3",android:"1:294766590074:android:f993b08bb3f300b2afe3c3"},
 "store-connect-hml":{web:"1:324469869942:web:0d50059ae896f7e3ae7e57",android:"1:324469869942:android:4482c313ccd8c0e9ae7e57"}});
const fail=r=>{throw new HttpsError("failed-precondition",r,{reason:r});};
function platform(db,request){const ids=APPS[db.projectId],id=request.app?.appId;if(!ids)fail("f10-platform-project-invalid");
 if(id===ids.android)return "android-online";if(id===ids.web)return "web-online";fail("f10-app-check-identity-required");}
function environment(db){require("./f10CatalogAdmission").environment(db);
 if(process.env.F10_ANDROID_ONLINE_WRITES!=="enabled"||!/^[a-f0-9]{64}$/.test(process.env.F10_ANDROID_ONLINE_RELEASE_SHA256||""))fail("f10-android-online-not-admitted");}
async function authorize(tx,db,storeId,expectedEpoch){
 environment(db);const parent=await require("./f10UnifiedSalesAdmission").authorize(tx,db,storeId);
 const control=(await tx.get(db.collection("f10Admission").doc(storeId))).data(),a=control.variantSales?.unified?.androidOnline;
 if(a?.contract!==CONTRACT||a.state!=="enabled"||a.platform!=="android-online"||a.applicationId!==APPLICATION_ID||a.firebaseAppId!==APPS[db.projectId].android||
 a.unifiedEpoch!==parent.epoch||a.writerEpoch!==control.variantSales.unified.writerEpoch||a.epoch!==parent.epoch+1||
 expectedEpoch!==undefined&&a.epoch!==expectedEpoch||a.releaseSha256!==process.env.F10_ANDROID_ONLINE_RELEASE_SHA256||
 !(a.changedAt instanceof Timestamp)||typeof a.changedBy!=="string"||!a.changedBy||typeof a.transitionId!=="string"||!a.transitionId)fail("f10-android-online-not-admitted");
 return {contract:"f10-independent-online-1",epoch:a.epoch};
}
async function catalogAdmission(tx,db,storeId,request,token){
 if(platform(db,request)==="android-online")return authorize(tx,db,storeId,token?.epoch);
 return require("./f10CatalogAdmission").authorize(tx,db,storeId,token?.epoch);
}
async function transition(db,raw){
 environment(db);const keys="actorUid,expectedAndroidEpoch,expectedUnifiedEpoch,reason,releaseSha256,requestId,storeId";
 if(!raw||Object.keys(raw).sort().join(",")!==keys)fail("f10-android-invalid-transition");const c=Object.freeze({...raw});
 for(const k of ["actorUid","storeId","requestId"])if(typeof c[k]!=="string"||!/^[A-Za-z0-9_-]{1,128}$/.test(c[k]))fail("f10-android-invalid-identity");
 if(c.expectedUnifiedEpoch!==3||c.expectedAndroidEpoch!==0||c.releaseSha256!==process.env.F10_ANDROID_ONLINE_RELEASE_SHA256||typeof c.reason!=="string"||!c.reason.trim()||c.reason.length>1024)fail("f10-android-invalid-transition");
 return db.runTransaction(async tx=>{
  const op=(await tx.get(db.collection("f10AdmissionOperators").doc(c.actorUid))).data();
  if(op?.enabled!==true||op.projectId!==db.projectId||!op.storeIds?.includes(c.storeId)||op.releaseSha256!==process.env.F10_PILOT_RELEASE_SHA256)fail("f10-android-operator-denied");
  const audit=db.collection("f10AdmissionAudit").doc(createHash("sha256").update(JSON.stringify([c.storeId,c.requestId])).digest("hex")),prior=await tx.get(audit);
  if(prior.exists){if(!isDeepStrictEqual(prior.data().command,c))fail("f10-android-identity-conflict");return {...prior.data().result,replayed:true};}
  const unified=await require("./f10UnifiedSalesAdmission").authorize(tx,db,c.storeId,c.expectedUnifiedEpoch),ref=db.collection("f10Admission").doc(c.storeId),control=(await tx.get(ref)).data();
  if(control.variantSales.unified.androidOnline)fail("f10-android-already-configured");
  const result={contract:CONTRACT,state:"enabled",epoch:unified.epoch+1,platform:"android-online",replayed:false};
  tx.update(ref,{"variantSales.unified.androidOnline":{contract:CONTRACT,state:"enabled",epoch:result.epoch,unifiedEpoch:unified.epoch,writerEpoch:control.variantSales.unified.writerEpoch,
   platform:"android-online",applicationId:APPLICATION_ID,firebaseAppId:APPS[db.projectId].android,releaseSha256:c.releaseSha256,changedBy:c.actorUid,transitionId:c.requestId,changedAt:FieldValue.serverTimestamp()}});
  tx.create(audit,{command:c,before:{unifiedEpoch:unified.epoch,androidOnline:null},result,createdAt:FieldValue.serverTimestamp()});return result;
 },{maxAttempts:1});
}
module.exports={CONTRACT,APPLICATION_ID,APPS,platform,authorize,catalogAdmission,transition};
