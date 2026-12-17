"use strict";
const PROJECT="store-connect-app",WEB_APP="1:294766590074:web:fbe25231b8ef11d8afe3c3";
const PRODUCTION_STORES=Object.freeze(['yeq1EoG6PNUseAEojwa8','MKbZSI6ncHYZAEmFvCv9']);
const HML_PROJECT="store-connect-hml",HML_STORES=Object.freeze(['android-f10-farma-hml','android-f10-aminah-hml']);
function configuredStores(env=process.env){
 let stores;try{stores=JSON.parse(env.F10_PILOT_STORE_IDS||'');}catch(_){throw Error('pilot-store-list-required');}
 const hml=env.GCLOUD_PROJECT===HML_PROJECT;
 if(!Array.isArray(stores)||!(stores.length===2||hml&&stores.length===3)||new Set(stores).size!==stores.length||!stores.every(s=>typeof s==='string'&&/^[A-Za-z0-9_-]{1,128}$/.test(s))||env.F10_PILOT_STORE_ID)throw Error('pilot-store-list-invalid');
 if(hml&&!stores.every(s=>[...HML_STORES,'F1ediJCWm8kmUKy3vTK1'].includes(s)))throw Error('pilot-store-list-not-admitted');
 if(!(env.GCLOUD_PROJECT===HML_PROJECT?HML_STORES:PRODUCTION_STORES).every(s=>stores.includes(s)))throw Error('pilot-store-list-not-admitted');
 return stores;
}
function isProductionStore(storeId){return PRODUCTION_STORES.includes(storeId);}
function isAllowedStore(storeId,env=process.env){return configuredStores(env).includes(storeId);}
function productionRuntime(db,env=process.env){
 if(db.projectId===HML_PROJECT){
  if(env.GCLOUD_PROJECT!==HML_PROJECT||env.F10_PILOT_PROJECT!==HML_PROJECT||env.F10_ANDROID_HML_CANDIDATE!=="enabled"||
     env.GOOGLE_CLOUD_PROJECT&&env.GOOGLE_CLOUD_PROJECT!==HML_PROJECT||env.FIRESTORE_EMULATOR_HOST&&!/^(127\.0\.0\.1|localhost):\d+$/.test(env.FIRESTORE_EMULATOR_HOST))throw Error('f10-hml-identity-required');
  configuredStores(env);return;
 }
 if(db.projectId!==PROJECT||env.GCLOUD_PROJECT!==PROJECT||
    (env.GOOGLE_CLOUD_PROJECT&&env.GOOGLE_CLOUD_PROJECT!==PROJECT)||
    env.FIRESTORE_EMULATOR_HOST||env.FIREBASE_AUTH_EMULATOR_HOST||env.FUNCTIONS_EMULATOR||env.FIREBASE_DEBUG_MODE||env.FIREBASE_DEBUG_FEATURES||
    env.F10_PILOT_PROJECT!==PROJECT||!/^[a-f0-9]{64}$/.test(env.F10_PILOT_RELEASE_SHA256||''))throw Error('pilot-production-target-not-admitted');
 configuredStores(env);
}
function store(db,storeId,env=process.env){productionRuntime(db,env);if(!isAllowedStore(storeId,env))throw Error('pilot-store-not-admitted');}
function writes(db,storeId,env=process.env){store(db,storeId,env);if(env.F10_PILOT_WRITES!=='enabled')throw Error('pilot-production-writes-disabled');}
function caller(db,request,env=process.env){productionRuntime(db,env);if(request.app?.appId!==WEB_APP)throw Error('pilot-web-app-check-identity-required');}
module.exports={PROJECT,WEB_APP,isProductionStore,configuredStores,isAllowedStore,productionRuntime,store,writes,caller};
