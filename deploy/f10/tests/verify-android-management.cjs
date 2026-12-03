'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
process.env.NODE_PATH=path.resolve(__dirname,'../hml/functions/node_modules');require('node:module').Module._initPaths();
delete process.env.GOOGLE_APPLICATION_CREDENTIALS;
const project='store-connect-hml',storeId='android-f10-farma-hml',other='android-f10-aminah-hml',uid='android-hml-owner',hash=n=>String(n).repeat(64);
Object.assign(process.env,{GCLOUD_PROJECT:project,GOOGLE_CLOUD_PROJECT:project,FIRESTORE_EMULATOR_HOST:'127.0.0.1:8845',GCE_METADATA_HOST:'127.0.0.1:9',FUNCTIONS_EMULATOR:'true',F10_ANDROID_HML_CANDIDATE:'enabled',F10_PILOT_PROJECT:project,F10_PILOT_STORE_IDS:JSON.stringify([storeId,other]),F10_PILOT_RELEASE_SHA256:hash(1),F10_INDEPENDENT_PROJECT:project,F10_INDEPENDENT_WRITES:'disabled',F10_PILOT_WRITES:'disabled',F10_CATALOG_WRITES:'enabled',F10_CATALOG_RULES_SHA256:hash(5),F10_CATALOG_RELEASE_SHA256:hash(2),F10_VARIANT_SALES_WRITES:'enabled',F10_VARIANT_SALES_STORE_ID:storeId,F10_VARIANT_SALES_RELEASE_SHA256:hash(3),F10_UNIFIED_SALES_WRITES:'enabled',F10_UNIFIED_SALES_STORE_ID:storeId,F10_UNIFIED_SALES_RELEASE_SHA256:hash(4),F10_ANDROID_ONLINE_WRITES:'enabled',F10_ANDROID_ONLINE_RELEASE_SHA256:hash(6)});
const admin=require('firebase-admin'),{Timestamp}=require('firebase-admin/firestore');admin.initializeApp({projectId:project});const db=admin.firestore();
const android=require(path.resolve(__dirname,'../hml/functions/products/f10AndroidOnlineAdmission')),sales=require(path.resolve(__dirname,'../hml/functions/sales/variantSaleV1')),registration=require(path.resolve(__dirname,'../hml/functions/products/registerVariantProductV1')),caps=require(path.resolve(__dirname,'../hml/functions/products/f10Admission'));
const scope={projectId:project,storeId,uid},web={auth:{uid},app:{appId:android.APPS[project].web}},native={auth:{uid},app:{appId:android.APPS[project].android}};
const management=require(path.resolve(__dirname,'../hml/functions/products/manageVariantProductV1'));
(async()=>{fs.mkdirSync(path.resolve(__dirname,'results'),{recursive:true});
 assert.equal(db.projectId,project);assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:8845');
 const found=await db.collection('stores').doc(storeId).collection('products').where('name','==','Camiseta HML').get();
 assert(found.size>0);const productId=found.docs[0].id;
 const state=await management.getVariantProductManagementStateV1.run({...native,data:{scope,productId}});
 assert.equal(state.platform,'android-online');assert.equal(state.f10Admission.epoch,4);assert.equal(state.canMutate,true);
 const command={schemaVersion:1,requestId:'native-manage-photo-'+Date.now(),scope,productId,variantId:null,
 expectedFingerprint:state.fingerprint,f10Admission:state.f10Admission,action:'editParent',
 changes:{commercial:{priceCents:1000,imageUrl:'https://example.com/hml-replaced.png'}},reason:'Synthetic HML Android image adaptation'};
 const result=await management.manageVariantProductV1.run({...native,data:command});assert.equal(result.status,'confirmed');
 const replay=await management.manageVariantProductV1.run({...native,data:command});assert.equal(replay.replayed,true);
 const next=await management.getVariantProductManagementStateV1.run({...native,data:{scope,productId}});
 assert.equal(next.rows.find(r=>r.variantId===null).commercial.configuration.imageUrl,'https://example.com/hml-replaced.png');
 assert.deepEqual(next.rows.filter(r=>r.variantId!==null).map(r=>r.commercial.configuration.imageUrl),state.rows.filter(r=>r.variantId!==null).map(r=>r.commercial.configuration.imageUrl));
 const report={status:'PASS',checks:['Existing manager accepts separate Android epoch4','Same edit-parent contract persists photo and preserves variant policies','Management receipt replays without a second mutation'],project,emulator:'127.0.0.1:8845',productionWrites:0,deviceActions:0};
 fs.writeFileSync(path.resolve(__dirname,'results/ANDROID_MANAGEMENT_RESULT.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));await admin.app().delete();
})().catch(async e=>{console.error(e);await admin.app().delete();process.exitCode=1;});
