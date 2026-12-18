const fs=require('fs'),path=require('path'),assert=require('assert/strict');
const {initializeTestEnvironment,assertFails,assertSucceeds}=require('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,updateDoc,deleteDoc,serverTimestamp}=require('firebase/firestore');
if(process.env.FIRESTORE_EMULATOR_HOST!=='127.0.0.1:8196')throw Error('isolated-emulator-required');
async function run(){
 const rules=fs.readFileSync(path.join(__dirname,'../deploy/f16/prod/firestore.rules'),'utf8');
 const env=await initializeTestEnvironment({projectId:'demo-f16c2',firestore:{host:'127.0.0.1',port:8196,rules}});
 try{
 await env.clearFirestore();await env.withSecurityRulesDisabled(async c=>{
  for(const [p,d] of Object.entries({'users/allowed':{storeId:'storeA',role:'admin',accessStatus:'active'},'users/other':{storeId:'storeB',role:'admin',accessStatus:'active'},'stores/storeA':{name:'Synthetic',subscriptionStatus:'active',subscriptionType:'business',document:'12345678000199'},'stores/storeA/cashChecks/one':{revision:1},'stores/storeB/cashChecks/one':{revision:1},'f15Admission/storeA':{schemaVersion:1,projectId:'demo-f16c2',storeId:'storeA',enabled:true},'stores/storeA/cash_flow/old':{amount:1,type:'Entrada'}}))await setDoc(doc(c.firestore(),p),d);
 });
 // Reused F16-A assertions: every direct cashChecks access fails, including generic-match overlap.
 for(const uid of ['allowed','other']){const db=env.authenticatedContext(uid).firestore();for(const store of ['storeA','storeB']){const ref=doc(db,`stores/${store}/cashChecks/one`);await assertFails(getDoc(ref));await assertFails(setDoc(ref,{revision:2}));await assertFails(updateDoc(ref,{revision:2}));await assertFails(deleteDoc(ref));}const grant=doc(db,'f15Admission/storeA');await assertFails(getDoc(grant));await assertFails(setDoc(grant,{enabled:true}));await assertFails(updateDoc(grant,{enabled:false}));await assertFails(deleteDoc(grant));}
 const anon=env.unauthenticatedContext().firestore();await assertFails(getDoc(doc(anon,'stores/storeA/cashChecks/one')));
 const db=env.authenticatedContext('allowed').firestore();const legacy=doc(db,'stores/storeA/f16aLegacyExample/one');await assertSucceeds(setDoc(legacy,{value:1}));assert.equal((await assertSucceeds(getDoc(legacy))).data().value,1);
 await assertFails(getDoc(doc(env.authenticatedContext('other').firestore(),'stores/storeA/f16aLegacyExample/one')));
 await assertSucceeds(getDoc(doc(db,'stores/storeA/cash_flow/old')));
 await assertFails(getDoc(doc(env.authenticatedContext('other').firestore(),'stores/storeA/cash_flow/old')));
 const store=doc(db,'stores/storeA');await assertSucceeds(updateDoc(store,{name:'Synthetic updated'}));
 await assertSucceeds(updateDoc(store,{pixQrCodePath:'pix_qrcodes/storeA/test.jpg',pixQrCodeUrl:'https://firebasestorage.googleapis.com/v0/b/store-connect-app.firebasestorage.app/o/pix_qrcodes%2FstoreA%2Ftest.jpg?alt=media',pixQrCodeUpdatedAt:serverTimestamp()}));
 await assertSucceeds(updateDoc(store,{perfilFiscal:{razaoSocial:'Synthetic Fiscal'}}));
 await assertFails(updateDoc(store,{perfilFiscal:{razaoSocial:'Synthetic Fiscal',cnpj:'different'}}));
 console.log('PASS: F16-A direct protections reused; cross-store, legacy cash, PIX and fiscal boundaries verified locally');
 }finally{await env.cleanup();}
}
run().catch(e=>{console.error(e.message);process.exitCode=1;});
