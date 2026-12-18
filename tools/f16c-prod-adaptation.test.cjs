const assert=require('node:assert/strict');
const {run,PROJECT,STORES}=require('./f16c-f15-prod-admission.cjs');
async function check(storeId,mode,extra={}){
 let data={schemaVersion:1,projectId:PROJECT,storeId,enabled:mode!=='enable',keep:'same'},calls=0,writes=0;
 const snapshot=()=>({exists:mode!=='admit',data:()=>mode==='admit'?undefined:{...data}});
 const ref={get:async()=>snapshot()};
 const db={projectId:PROJECT,collection:()=>({doc:()=>ref}),runTransaction:async(fn,opts)=>{
  calls++;assert.equal(opts.maxAttempts,1);if(extra.conflict)throw Error('ABORTED');
  await fn({get:async()=>snapshot(),update:(_,v)=>{assert.deepEqual(Object.keys(v),['enabled']);Object.assign(data,v);writes++;},create:(_,v)=>{data=v;writes++;}});
 }};
 // Admission creation uses a subsequent read of its now-existing document.
 if(mode==='admit')ref.get=async()=>({exists:writes>0,data:()=>writes?data:undefined});
 const options={projectId:PROJECT,storeId,mode,apply:true,reason:'local-test',...extra};
 try{await run(db,options);return{calls,writes,data};}catch(e){return{calls,writes,error:e.message};}
}
(async()=>{
 for(const store of STORES)for(const mode of ['disable','enable']){const r=await check(store,mode);assert.equal(r.writes,1);assert.equal(r.data.keep,'same');assert.equal(r.data.enabled,mode==='enable');}
 for(const options of [{projectId:'store-connect-hml'},{storeId:'foreign'},{conflict:true}]){const r=await check(STORES[0],'disable',options);assert.equal(r.writes,0);assert.ok(r.error);if(options.conflict)assert.equal(r.calls,1);}
 const preview=await check(STORES[0],'disable',{apply:false});assert.equal(preview.writes,0);
 const created=await check(STORES[0],'admit');assert.equal(created.writes,1);assert.equal(created.data.enabled,true);
 console.log('PASS: 9 local PROD adaptation scenarios; no SDK/network');
})().catch(e=>{console.error(e);process.exitCode=1;});
