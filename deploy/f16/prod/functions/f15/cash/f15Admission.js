"use strict";
const shared=require('../sales/commercialOperationContext');
function destination(){
  const project=require('firebase-admin').app().options.projectId;
  if(process.env.FUNCTIONS_EMULATOR==='true' && /^demo-/.test(project) && process.env.GCLOUD_PROJECT===project && /^(127\.0\.0\.1|localhost):\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST||''))return project;
  if(!['store-connect-app','store-connect-hml'].includes(project)||process.env.GCLOUD_PROJECT!==project||process.env.FIRESTORE_EMULATOR_HOST||process.env.F15_CASH_PROJECT!==project)shared.fail('f15-destination-disabled');
  return project;
}
async function admitted(tx,db,storeId,project){
  if(project==='store-connect-app'&&!['yeq1EoG6PNUseAEojwa8','MKbZSI6ncHYZAEmFvCv9'].includes(storeId))return false;
  const snap=await tx.get(db.collection('f15Admission').doc(storeId));
  const grant=snap.data();
  return !!(snap.exists&&grant.schemaVersion===1&&grant.projectId===project&&grant.storeId===storeId&&grant.enabled===true);
}
async function requireAdmission(tx,db,storeId,project){if(!await admitted(tx,db,storeId,project))shared.fail('f15-store-not-admitted','permission-denied');}
module.exports={destination,admitted,requireAdmission};
