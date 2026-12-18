const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const source=fs.readFileSync(__dirname+'/../deploy/f16/prod/functions/f15/cash/f15Admission.js','utf8');
const moduleMock={exports:{}};
vm.runInNewContext(source,{module:moduleMock,require:()=>({fail:()=>{throw Error('denied');}}),process:{env:{}}});
(async()=>{
 let reads=0;const db={collection:()=>({doc:id=>id})};
 const tx={get:async id=>{reads++;return{exists:true,data:()=>({schemaVersion:1,projectId:'store-connect-app',storeId:id,enabled:true})};}};
 for(const id of ['yeq1EoG6PNUseAEojwa8','MKbZSI6ncHYZAEmFvCv9'])assert.equal(await moduleMock.exports.admitted(tx,db,id,'store-connect-app'),true);
 assert.equal(await moduleMock.exports.admitted(tx,db,'foreign','store-connect-app'),false);assert.equal(reads,2);
 const off={get:async()=>({exists:true,data:()=>({schemaVersion:1,projectId:'store-connect-app',storeId:'yeq1EoG6PNUseAEojwa8',enabled:false})})};
 assert.equal(await moduleMock.exports.admitted(off,db,'yeq1EoG6PNUseAEojwa8','store-connect-app'),false);
 console.log('PASS: 4 backend PROD admission boundary cases, no SDK/network');
})().catch(e=>{console.error(e);process.exitCode=1;});
