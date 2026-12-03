"use strict";
// Exact extraction of the already-reviewed legacy barrier; no admin transitions,
// financial handlers, public-legacy onboarding or new runtime configuration.
const {Timestamp}=require("firebase-admin/firestore");
const {HttpsError}=require("firebase-functions/v2/https");
const CONTRACT="pilot-simple-writer-1";
const ref=(db,storeId)=>db.collection("pilotWriterPolicy").doc(storeId);
const fail=r=>{throw new HttpsError("failed-precondition",r,{reason:r});};
function valid(p,db,storeId){return p?.contract===CONTRACT&&p.projectId===db.projectId&&p.storeId===storeId&&p.schemaVersion===1&&
 ["preparing","protected","paused"].includes(p.state)&&Number.isSafeInteger(p.epoch)&&p.epoch>0&&
 p.changedAt instanceof Timestamp&&typeof p.changedBy==="string"&&!!p.changedBy&&typeof p.transitionId==="string"&&!!p.transitionId&&
 (/^demo-/.test(db.projectId)||(require('./pharmacyProductionTarget').isProductionStore(storeId)&&
  p.releaseSha256===process.env.F10_PILOT_RELEASE_SHA256&&/^[a-f0-9]{64}$/.test(p.cutoverAuditId||'')));}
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
module.exports={legacyAllowed};
