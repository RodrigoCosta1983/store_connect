// Local synthetic checks of the new PROD entry boundary only. No SDK/network/db.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict'),path=require('node:path');
const stage=__dirname,source=path.resolve(stage,'../prod/functions'),record=JSON.parse(fs.readFileSync(path.resolve(stage,'../prod/runtime-record.json'))),plan={functions:Object.fromEntries(Object.entries(record.functions).map(([n,p])=>[n,{F10EnvironmentAfter:p.F10Environment}]))};
const env={...plan.functions.getF10CapabilitiesV1.F10EnvironmentAfter,GCLOUD_PROJECT:'store-connect-app',GOOGLE_CLOUD_PROJECT:'store-connect-app'};
class HttpsError extends Error{constructor(code,message,details){super(message);this.code=code;this.details=details;}}
class Timestamp{}
const controls=new Map(),db={projectId:'store-connect-app',collection:n=>({doc:id=>({id,path:n+'/'+id})})};
const tx={get:async ref=>({data:()=>controls.get(ref.id)})};
let catalogueGuardCalls=0,parentGuardCalls=0;
function load(name,requireImpl){const mod={exports:{}};vm.runInNewContext('(function(require,module,exports,process){'+fs.readFileSync(path.join(source,name),'utf8')+'\n})',{},{filename:name})(requireImpl,mod,mod.exports,{env});return mod.exports;}
const target=load('pilot/pharmacyProductionTarget.js',()=>{throw Error('Unexpected import');});
const android=load('products/f10AndroidOnlineAdmission.js',name=>{
 if(name==='firebase-functions/v2/https')return {HttpsError};
 if(name==='firebase-admin/firestore')return {Timestamp,FieldValue:{serverTimestamp:()=>{throw Error('No writes allowed');}}};
 if(name==='node:crypto')return require(name);if(name==='node:util')return require(name);
 if(name==='./f10CatalogAdmission')return {environment:()=>{catalogueGuardCalls++;}};
 if(name==='./f10UnifiedSalesAdmission')return {authorize:async()=>{parentGuardCalls++;return {contract:'f10-independent-online-1',epoch:3};}};
 throw Error('Unexpected Android contract import '+name);
});
const handler=new Proxy({}, {get:()=>({run:async()=>({dispatched:true})})});
const exported=load('index.js',name=>{
 if(name==='firebase-admin')return {};
 if(name==='./pilot/firestoreBootstrap')return {createBootstrap:()=>async()=>db};
 if(name==='firebase-functions/v2')return {setGlobalOptions:()=>{}};
 if(name==='firebase-functions/v2/https')return {HttpsError,onCall:(options,fn)=>{fn.options=options;return fn;}};
 if(name==='./pilot/pilotWriterPolicy')return {environment:()=>{}};
 if(name==='./pilot/pharmacyProductionTarget')return target;
 if(name==='./products/f10AndroidOnlineAdmission')return android;
 return handler;
});
const farma='MKbZSI6ncHYZAEmFvCv9',aminah='yeq1EoG6PNUseAEojwa8',web='1:294766590074:web:fbe25231b8ef11d8afe3c3',native='1:294766590074:android:f993b08bb3f300b2afe3c3';
for(const store of [farma,aminah])controls.set(store,{variantSales:{unified:{writerEpoch:1}}});
const req=(appId,storeId,uid='synthetic-user')=>({app:{appId},auth:{uid},data:{scope:{projectId:'store-connect-app',storeId,uid}}});
const checks=[];async function pass(name,fn){await fn();checks.push(name);}
(async()=>{
 const cap=exported.getF10CapabilitiesV1;
 await pass('Web CONECT_FARMA boundary preserved',async()=>assert.equal((await cap(req(web,farma))).dispatched,true));
 await pass('Web AMINAH boundary preserved',async()=>assert.equal((await cap(req(web,aminah))).dispatched,true));
 await pass('Registered Android identity reaches F10 handler',async()=>assert.equal((await cap(req(native,farma))).dispatched,true));
 await pass('Unknown App Check identity denied',async()=>assert.rejects(cap(req('other-app',farma)),e=>e.code==='permission-denied'));
 await pass('Scope UID mismatch denied',async()=>{const r=req(native,farma);r.data.scope.uid='different';await assert.rejects(cap(r),e=>e.code==='permission-denied');});
 await pass('Third store denied',async()=>assert.rejects(cap(req(native,'third-store')),e=>e.code==='permission-denied'));
 await pass('Missing Auth denied',async()=>{const r=req(native,farma);delete r.auth;await assert.rejects(cap(r),e=>e.code==='unauthenticated');});
 await pass('Pilot endpoint remains Web-only',async()=>assert.rejects(exported.pilotInstantV1(req(native,farma)),e=>e.code==='permission-denied'));
 for(const name of plan.functions?Object.keys(plan.functions):[])assert.equal(exported[name].options.enforceAppCheck,true);
 await pass('Android without nominal admission denied',async()=>assert.rejects(android.authorize(tx,db,farma),e=>e.message==='f10-android-online-not-admitted'));
 const enabled={contract:'f10-android-online-1',state:'enabled',platform:'android-online',applicationId:'com.storeeconnect.app',firebaseAppId:native,unifiedEpoch:3,writerEpoch:1,epoch:4,releaseSha256:env.F10_ANDROID_ONLINE_RELEASE_SHA256,changedAt:new Timestamp(),changedBy:'synthetic-operator',transitionId:'synthetic-transition'};
 controls.set(farma,{variantSales:{unified:{writerEpoch:1,androidOnline:enabled}}});
 await pass('Valid nominal Android admission returns epoch4',async()=>assert.equal((await android.authorize(tx,db,farma,4)).epoch,4));
 await pass('AMINAH remains denied without its own Android admission',async()=>assert.rejects(android.authorize(tx,db,aminah),e=>e.message==='f10-android-online-not-admitted'));
 await pass('Stale Android epoch denied',async()=>assert.rejects(android.authorize(tx,db,farma,3),e=>e.message==='f10-android-online-not-admitted'));
 await pass('Android runtime disabled denies admission',async()=>{env.F10_ANDROID_ONLINE_WRITES='disabled';await assert.rejects(android.authorize(tx,db,farma),e=>e.message==='f10-android-online-not-admitted');env.F10_ANDROID_ONLINE_WRITES='enabled';});
 await pass('Wrong Android release binding denied',async()=>{enabled.releaseSha256='0'.repeat(64);await assert.rejects(android.authorize(tx,db,farma),e=>e.message==='f10-android-online-not-admitted');});
 const result={status:'PASS',scope:'14 local synthetic checks of the new PROD boundary and existing HML nominal Android contract; not commercial tests or evidence of a PROD transition',checks,catalogueGuardCalls,parentGuardCalls,networkCalls:0,firestoreWrites:0,productionMutations:0};
 console.log(JSON.stringify({status:'PASS',checks:checks.length,productionMutations:0}));
})().catch(e=>{console.error(e);process.exitCode=1;});
