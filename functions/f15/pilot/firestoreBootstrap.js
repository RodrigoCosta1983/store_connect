'use strict';
const {HttpsError}=require('firebase-functions/v2/https');
const {PROJECT}=require('./pharmacyProductionTarget');

// Resolve once, before constructing any Firestore client or reading db.projectId.
// ADC getProjectId is provided by the pinned firebase-admin 13.7.0 credential.
// There is deliberately no literal-project, demo, emulator or credential fallback.
function createBootstrap(admin,{env=process.env,timeoutMs=5000}={}){
 const target=env.F10_PILOT_PROJECT==='store-connect-hml'&&env.F10_ANDROID_HML_CANDIDATE==='enabled'?'store-connect-hml':PROJECT;
 let ready;
 return function readyFirestore(){
  if(!ready)ready=(async()=>{
   let timer;
   try{
    if(env.F10_PILOT_PROJECT!==target||env.F10_INDEPENDENT_PROJECT!==target)
     throw Error('target-mismatch');
    for(const key of ['GCLOUD_PROJECT','GOOGLE_CLOUD_PROJECT'])
     if(env[key]!==undefined&&env[key]!==target)throw Error('project-conflict');
    const credential=admin.credential.applicationDefault();
    if(typeof credential.getProjectId!=='function')throw Error('identity-api-unavailable');
    const projectId=await Promise.race([
     credential.getProjectId(),
     new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('identity-timeout')),timeoutMs);})
    ]);
    if(projectId!==target)throw Error('resolved-project-mismatch');
    // Reject declared contradictions even if the asynchronous resolution raced
    // with a change. Never overwrite a supplied project identity.
    for(const key of ['GCLOUD_PROJECT','GOOGLE_CLOUD_PROJECT'])
     if(env[key]!==undefined&&env[key]!==projectId)throw Error('project-conflict');
    let app=admin.apps.find(a=>a.name==='[DEFAULT]');
    if(app&&app.options.projectId!==projectId)throw Error('existing-app-project-mismatch');
    if(!app)app=admin.initializeApp({projectId,credential});
    const db=admin.firestore(app);
    // Explicit projectId initializes this getter without a Firestore read,
    // private initializeIfNeeded(), dummy document or business transaction.
    if(db.projectId!==projectId)throw Error('firestore-project-mismatch');
    // Existing guards require this alias. Normalize ONLY an absent alias from
    // the successfully resolved ADC identity, never from a hard-coded default.
    // This is in-process metadata; no remote env/config or admission is changed.
    if(env.GCLOUD_PROJECT===undefined)env.GCLOUD_PROJECT=projectId;
    return db;
   }catch(_){
    // Fail closed with a typed error; do not leak credential/metadata details.
    throw new HttpsError('failed-precondition','pilot-firestore-bootstrap-unavailable');
   }finally{clearTimeout(timer);}
  })();
  // Cache success OR rejection for the instance; never retry a failed bootstrap
  // automatically and never dispatch a financial handler before it resolves.
  return ready;
 };
}
module.exports={createBootstrap};
