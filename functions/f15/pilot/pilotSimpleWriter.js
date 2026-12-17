"use strict";
const admin=require("firebase-admin"),{onCall,HttpsError}=require("firebase-functions/v2/https");
const policy=require("./pilotWriterPolicy");
const factories={instant:()=>require("../sales/confirmSaleV2"),deferred:()=>require("../sales/createDeferredSaleV1"),
 offline:()=>require("../sales/syncOfflineSaleV1"),split:()=>require("../sales/syncOfflineSaleV1"),
 cash:()=>require("../sales/createManualCashV1"),debt:()=>require("../sales/receiveDebtPaymentV1"),
 productCreate:()=>require('../products/createProduct'),productUpdate:()=>require('../products/updateProduct')};
async function execute(kind,request,queryOnly=false){
 if(!request.auth?.uid)throw new HttpsError("unauthenticated","pilot-auth-required");
 const db=admin.firestore(),envelope=JSON.parse(JSON.stringify(request.data));
 if(db.projectId==='store-connect-app'&&!queryOnly&&['offline','split'].includes(kind)) {
  throw new HttpsError('failed-precondition','pilot-web-operation-not-enabled');
 }
 const product=['productCreate','productUpdate'].includes(kind);
 if(product){const c=envelope?.command;if(!c||Object.keys(c).sort().join()!=='payloadJson,requestId,schemaVersion,scope'||
  c.schemaVersion!==1||typeof c.payloadJson!=='string'||!c.scope||Object.keys(c.scope).sort().join()!=='projectId,storeId,uid'||c.scope.uid!==request.auth.uid||c.scope.projectId!==db.projectId)
  throw new HttpsError('invalid-argument','pilot-product-envelope-invalid');}
 const composition=policy.composition(db,envelope,kind);
 const handlers=factories[kind]().createPilotHandlers(composition,product?envelope.command.scope:kind==="split");
 return handlers[queryOnly?"query":"send"]({...request,data:envelope.command});
}
async function capabilities(request){
 const db=admin.firestore();policy.environment(db);
 const shared=require("../sales/commercialOperationContext"),core=require("../products/productVariantsC1").localMutationSupport;
 const scope=core.scopeOf(request.data?.scope);
 return db.runTransaction(async tx=>{const {store,data}=await shared.authorize(tx,db,request.auth,scope),p=(await tx.get(policy.ref(db,store.id))).data();
  let writes=false;try{policy.assertNewEffects(db,store.id);writes=true;}catch(_){/* receipt queries remain available */}
  const valid=policy.valid(p,db,store.id),marked=Object.hasOwn(data,"pilotSimpleWriterContract"),active=valid&&p.state==="protected"&&data.pilotSimpleWriterContract===policy.CONTRACT;
  return {scope,contract:policy.CONTRACT,state:active?"protected":marked?"paused":valid?p.state:"legacy",epoch:valid?p.epoch:null,
   backendRequired:marked||valid&&["protected","paused"].includes(p.state),newEffectsAllowed:active&&writes};});
}
const opts={region:"us-central1",timeoutSeconds:60,enforceAppCheck:true};
const api={execute,capabilities};
for(const kind of Object.keys(factories)){
 const label=kind[0].toUpperCase()+kind.slice(1);
 api["pilot"+label+"V1"]=onCall(opts,r=>execute(kind,r));
 api["getPilot"+label+"ResultV1"]=onCall(opts,r=>execute(kind,r,true));
}
api.getPilotWriterCapabilitiesV1=onCall(opts,capabilities);
module.exports=api;
