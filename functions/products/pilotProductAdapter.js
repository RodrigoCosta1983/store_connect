"use strict";
const policy=require('../pilot/pilotWriterPolicy'),{HttpsError}=require('firebase-functions/v2/https');
module.exports=function handlers(callable,contexts,composition,scope){
 policy.trusted(composition);
 const run=async(request,queryOnly)=>{
  const c=request.data;let payload;
  try{if(typeof c?.payloadJson!=='string'||Buffer.byteLength(c.payloadJson)>400000)throw Error();payload=JSON.parse(c.payloadJson);}catch(_){throw new HttpsError('invalid-argument','pilot-product-payload-invalid');}
  if(c?.schemaVersion!==1||c.requestId!==payload?.requestId||!scope||scope.uid!==request.auth?.uid||
    scope.projectId!==require('firebase-admin').firestore().projectId)throw new HttpsError('invalid-argument','pilot-product-command-invalid');
  const inner={...request,data:payload};contexts.set(inner,{composition,scope,queryOnly});
  const result=await callable.run(inner);
  if(result.status==='not-recorded')return result;
  if(result.success!==true)throw new HttpsError('internal','pilot-product-result-invalid');
  return {...result,status:'confirmed',requestId:c.requestId};
 };
 return {send:r=>run(r,false),query:r=>run(r,true)};
};
