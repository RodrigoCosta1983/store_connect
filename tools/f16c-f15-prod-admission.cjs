"use strict";
const PROJECT='store-connect-app';
const STORES=['yeq1EoG6PNUseAEojwa8','MKbZSI6ncHYZAEmFvCv9'];
async function run(db,{projectId,storeId,mode,apply=false,reason}){
  if(projectId!==PROJECT||db.projectId!==PROJECT)throw Error('wrong-project');
  if(!STORES.includes(storeId))throw Error('store-not-authorized');
  if(!['read','admit','disable','enable'].includes(mode))throw Error('invalid-mode');
  if(apply&&(!reason||!reason.trim()))throw Error('reason-required');
  const ref=db.collection('f15Admission').doc(storeId);
  const validate=s=>{
    if(!s.exists){if(mode!=='admit')throw Error('admission-missing');return;}
    const d=s.data();if(d.schemaVersion!==1||d.projectId!==PROJECT||d.storeId!==storeId||typeof d.enabled!=='boolean')throw Error('invalid-contract');
    if(mode==='admit')throw Error('admission-already-exists');
    if(mode!=='read'&&d.enabled!==(mode==='disable'))throw Error('unexpected-state');
  };
  const before=await ref.get();validate(before);
  if(!apply||mode==='read')return {preview:true,exists:before.exists,enabled:before.data()?.enabled};
  await db.runTransaction(async tx=>{
    const current=await tx.get(ref);validate(current);
    if(before.exists&&current.updateTime&&!current.updateTime.isEqual(before.updateTime))throw Error('version-changed');
    if(mode==='admit')tx.create(ref,{schemaVersion:1,projectId:PROJECT,storeId,enabled:true});
    else tx.update(ref,{enabled:mode==='enable'});
  },{maxAttempts:1});
  return {projectId:PROJECT,storeId,mode,reason,enabled:(await ref.get()).data().enabled};
}
module.exports={run,PROJECT,STORES};
if(require.main===module){
  const [storeId,mode,reason]=process.argv.slice(2);
  if(process.env.GCLOUD_PROJECT!==PROJECT||process.env.FIRESTORE_EMULATOR_HOST)throw Error('explicit-prod-required');
  const admin=require('../functions/node_modules/firebase-admin');const app=admin.initializeApp({projectId:PROJECT});
  run(admin.firestore(app),{projectId:PROJECT,storeId,mode,reason,apply:process.argv.includes('--apply')})
    .then(r=>console.log(JSON.stringify(r))).catch(e=>{console.error(e.message);process.exitCode=1;}).finally(()=>app.delete());
}
