'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
process.env.NODE_PATH=path.resolve(__dirname,'../hml/functions/node_modules');require('node:module').Module._initPaths();
delete process.env.GOOGLE_APPLICATION_CREDENTIALS;
const project='store-connect-hml',storeId='android-f10-farma-hml',other='android-f10-aminah-hml',uid='android-hml-owner',hash=n=>String(n).repeat(64);
Object.assign(process.env,{GCLOUD_PROJECT:project,GOOGLE_CLOUD_PROJECT:project,FIRESTORE_EMULATOR_HOST:'127.0.0.1:8845',GCE_METADATA_HOST:'127.0.0.1:9',FUNCTIONS_EMULATOR:'true',F10_ANDROID_HML_CANDIDATE:'enabled',F10_PILOT_PROJECT:project,F10_PILOT_STORE_IDS:JSON.stringify([storeId,other]),F10_PILOT_RELEASE_SHA256:hash(1),F10_INDEPENDENT_PROJECT:project,F10_INDEPENDENT_WRITES:'disabled',F10_PILOT_WRITES:'disabled',F10_CATALOG_WRITES:'enabled',F10_CATALOG_RULES_SHA256:hash(5),F10_CATALOG_RELEASE_SHA256:hash(2),F10_VARIANT_SALES_WRITES:'enabled',F10_VARIANT_SALES_STORE_ID:storeId,F10_VARIANT_SALES_RELEASE_SHA256:hash(3),F10_UNIFIED_SALES_WRITES:'enabled',F10_UNIFIED_SALES_STORE_ID:storeId,F10_UNIFIED_SALES_RELEASE_SHA256:hash(4),F10_ANDROID_ONLINE_WRITES:'enabled',F10_ANDROID_ONLINE_RELEASE_SHA256:hash(6)});
const admin=require('firebase-admin'),{Timestamp}=require('firebase-admin/firestore');admin.initializeApp({projectId:project});const db=admin.firestore();
const android=require(path.resolve(__dirname,'../hml/functions/products/f10AndroidOnlineAdmission')),sales=require(path.resolve(__dirname,'../hml/functions/sales/variantSaleV1')),registration=require(path.resolve(__dirname,'../hml/functions/products/registerVariantProductV1')),caps=require(path.resolve(__dirname,'../hml/functions/products/f10Admission'));
const scope={projectId:project,storeId,uid},web={auth:{uid},app:{appId:android.APPS[project].web}},native={auth:{uid},app:{appId:android.APPS[project].android}};
const checks=[],runId=Date.now().toString(36),productId='shirt-'+runId;
(async()=>{fs.mkdirSync(path.resolve(__dirname,'results'),{recursive:true});
 assert.equal(db.projectId,project);assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:8845');
 const now=Timestamp.now(),batch=db.batch();for(const id of [storeId,other]){
  batch.set(db.doc('stores/'+id),{subscriptionStatus:'active',subscriptionType:'business'});
  batch.set(db.doc('storeWriterAdmission/'+id),{schemaVersion:1,mode:'legacy',epoch:1,policyRevision:'f9-commercial-admission-1',changedBy:uid,changedAt:now,lastTransitionId:'synthetic-initial'});
  batch.set(db.doc('f10Admission/'+id),{contract:'f10-independent-online-1',contractVersion:1,projectId:project,storeId:id,state:'enabled',epoch:1,mode:'catalog-only',catalogContract:'f10-catalog-online-1',pilotWriterEpoch:null,catalogRulesSha256:hash(5),catalogReleaseSha256:hash(2),changedAt:now,changedBy:uid,transitionId:'synthetic-catalog',
   variantSales:{contract:'f10-variant-sales-online-1',state:'enabled',platform:'web-online',epoch:2,catalogEpoch:1,releaseSha256:hash(3),rulesSha256:hash(5),changedAt:now,changedBy:uid,transitionId:'synthetic-web-sales',unified:{contract:'f10-unified-web-sale-1',state:'enabled',epoch:3,variantSalesEpoch:2,writerEpoch:1,features:['mixed','split','deferred'],releaseSha256:hash(4),rulesSha256:hash(5),changedAt:now,changedBy:uid,transitionId:'synthetic-unified'}}});
 }
 batch.set(db.doc('users/'+uid),{storeId,role:'admin',accessStatus:'active'});batch.set(db.doc('f10AdmissionOperators/'+uid),{enabled:true,projectId:project,storeIds:[storeId,other],releaseSha256:hash(1)});await batch.commit();
 const webBefore=await caps.capabilities(db,{...web,data:{scope}});assert.equal(webBefore.f10Admission.epoch,1);assert.equal(webBefore.variantSales.unified.admission.epoch,3);
 await assert.rejects(()=>caps.capabilities(db,{...native,data:{scope}}),e=>e.details?.reason==='f10-android-online-not-admitted');checks.push('Android closed without separate admission; Web permission preserved');
 await android.transition(db,{actorUid:uid,storeId,requestId:'android-local-grant-'+runId,expectedUnifiedEpoch:3,expectedAndroidEpoch:0,releaseSha256:hash(6),reason:'Synthetic local HML platform verification only'});
 const cap=await caps.capabilities(db,{...native,data:{scope}});assert.equal(cap.platform,'android-online');assert.equal(cap.f10Admission.epoch,4);
 assert.deepEqual(await caps.capabilities(db,{...web,data:{scope}}),webBefore);checks.push('Controlled Android epoch4 grant preserves Web epochs1/2/3');
 const command={schemaVersion:1,requestId:'android-register-shirt-'+runId,productId,scope,f10Admission:cap.f10Admission,
  product:{productKind:'variantParent',name:'Camiseta HML',attributeDefinitions:[{attributeId:'color',label:'Cor',values:[{valueId:'blue',label:'Azul'}]},{attributeId:'size',label:'Tamanho',values:[{valueId:'small',label:'P'}]}]},commercial:{priceCents:1000,imageUrl:'https://example.com/hml-parent.png'},
  variants:[{variantId:'blue-small',variant:{name:'Variante',attributes:[{attributeId:'color',valueId:'blue'},{attributeId:'size',valueId:'small'}]},commercial:{priceCents:{mode:'inherit'},imageUrl:{mode:'inherit'}},initialStock:{kind:'setManualQuantity',quantity:5}}]};
 const created=await registration.register(db,{...native,data:command});assert.equal(created.status,'created');checks.push('Same catalog registration with Android token, colors/sizes and inherited photo');
 const choices=await sales.choices(db,{...native,data:{scope,productId,saleSchemaVersion:5}});assert.equal(choices.platform,'android-online');assert.equal(choices.f10Admission.epoch,4);assert.equal(choices.saleSchemaVersion,5);assert.deepEqual(choices.features,['mixed','split','deferred']);
 await db.doc('stores/'+storeId+'/products/simple').set({name:'Produto simples HML',price:5,quantidade:10,lotes:[],isArchived:false});
 const sale={schemaVersion:5,requestId:'android-online-mixed-'+runId,saleId:'android-online-mixed-'+runId,scope,origin:'online',saleKind:'instant',f10Admission:cap.f10Admission,items:[{productId,variantId:'blue-small',quantity:1,expectedUnitPriceCents:1000},{productId:'simple',quantity:1,expectedUnitPriceCents:500}],expectedTotalCents:1500,paymentMethod:'Dinheiro',notes:'Synthetic HML Android boundary',customerId:null,deferred:null};
 await assert.rejects(()=>sales.execute(db,{...native,data:{...sale,f10Admission:{contract:cap.f10Admission.contract,epoch:3}}}),e=>e.details?.reason==='f10-android-online-not-admitted');
 await assert.rejects(()=>sales.execute(db,{...web,data:sale}),e=>e.details?.reason==='unified-sales-not-admitted');checks.push('Attested app identity and frozen epochs prevent Web/Android permission substitution');
 assert.equal((await sales.execute(db,{...native,data:sale})).status,'confirmed');
 const leaf=db.doc('stores/'+storeId+'/products/'+productId+'/variants/blue-small');assert.equal((await leaf.get()).data().quantidade,4);assert.equal((await db.doc('stores/'+storeId+'/products/simple').get()).data().quantidade,9);
 assert.equal((await sales.execute(db,{...native,data:sale})).replayed,true);assert.equal((await leaf.get()).data().quantidade,4);checks.push('Native epoch uses same atomic mixed sale and idempotent receipt without second debit');
 process.env.F10_ANDROID_ONLINE_WRITES='disabled';assert.equal((await sales.execute(db,{...native,data:sale},true)).status,'confirmed');
 await assert.rejects(()=>sales.choices(db,{...native,data:{scope,productId,saleSchemaVersion:5}}),e=>e.details?.reason==='f10-android-online-not-admitted');checks.push('Gate blocks new Android effects while original result stays queryable');
 assert.throws(()=>android.platform(db,{app:{appId:'unrecognized'}}),e=>e.details?.reason==='f10-app-check-identity-required');
 await assert.rejects(()=>sales.execute(db,{...native,data:{...sale,origin:'offline'}},true));checks.push('Unknown attestation and offline variant origin remain denied');
 const original=await db.doc('f10Admission/'+other).get();assert.ok(!original.data().variantSales.unified.androidOnline);checks.push('Other HML store receives no Android grant');
 const result={status:'PASS',project,emulator:'127.0.0.1:8845',checks,productionWrites:0,deviceActions:0,realAppCheckAttestation:'NOT_EXECUTED'};fs.writeFileSync(path.resolve(__dirname,'results/ANDROID_BACKEND_RESULT.json'),JSON.stringify(result,null,2));console.log(JSON.stringify(result));await db.terminate();
})().catch(e=>{console.error(e);process.exitCode=1;});
