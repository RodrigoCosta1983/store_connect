"use strict";
const fs = require('node:fs'), vm = require('node:vm'), assert = require('node:assert/strict');
const source = fs.readFileSync(__dirname + '/f16a-f15-admission-toggle.cjs', 'utf8');
async function scenario({mode='disable', env={}, patch={}, conflict=false, abort=false, apply=true}={}) {
  let data={schemaVersion:1,projectId:'store-connect-hml',storeId:'F1ediJCWm8kmUKy3vTK1',enabled:mode==='enable'?false:true,extra:'preserved',...patch};
  const result={calls:0,writes:0,errors:[],data};
  const snapshot=()=>({exists:true,data:()=>({...data})});
  const ref={get:async()=>snapshot()};
  const db={collection:()=>({doc:()=>ref}),runTransaction:async(fn,options)=>{
    result.calls++; assert.equal(options.maxAttempts,1);
    if(abort) throw Error('ABORTED');
    await fn({get:async()=>{if(conflict)data.enabled=!data.enabled;return snapshot();},update:(_,change)=>{
      assert.deepEqual(Object.keys(change),['enabled']); result.writes++;Object.assign(data,change);
    }});
  }};
  const admin={initializeApp:()=>({delete:async()=>{}}),firestore:()=>db};
  const processMock={argv:['node','script',mode,...(apply?['--apply']:[])],env:{...env}};
  const context={require:()=>admin,process:processMock,console:{log:()=>{},error:e=>result.errors.push(e)}};
  try {vm.runInNewContext(source,context);} catch(e){result.errors.push(e.message);}
  await new Promise(resolve=>setImmediate(resolve));return result;
}
(async()=>{
  for(const mode of ['disable','enable']){const r=await scenario({mode});assert.equal(r.calls,1);assert.equal(r.writes,1);assert.equal(r.data.enabled,mode==='enable');assert.equal(r.data.extra,'preserved');}
  for(const options of [{env:{GCLOUD_PROJECT:'store-connect-app'}},{patch:{storeId:'foreign'}},{patch:{enabled:false}},{patch:{schemaVersion:2}},{patch:{projectId:'store-connect-app'}}]){const r=await scenario(options);assert.equal(r.writes,0);assert.ok(r.errors.length);}
  for(const options of [{conflict:true},{abort:true}]){const r=await scenario(options);assert.equal(r.calls,1);assert.equal(r.writes,0);assert.ok(r.errors.length);}
  const preview=await scenario({apply:false});assert.equal(preview.calls,0);assert.equal(preview.writes,0);
  console.log('PASS: 10 cenários locais; SDK simulado, nenhuma conexão remota');
})().catch(e=>{console.error(e);process.exitCode=1;});
