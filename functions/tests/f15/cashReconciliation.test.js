"use strict";
const test=require('node:test');
const assert=require('node:assert/strict');
const admin=require('firebase-admin');
const {Timestamp}=require('firebase-admin/firestore');
const shared=require('../../f15/sales/commercialOperationContext');
const admission=require('../../f15/cash/f15Admission');
const {execute,POLICY}=require('../../f15/cash/cashDayV1');

test('reconciliation without opening uses the same snapshot and refuses incomplete data',async()=>{
  const oldAuthorize=shared.authorize,oldDestination=admission.destination,oldRequire=admission.requireAdmission;
  const own=Object.getOwnPropertyDescriptor(admin,'firestore');
  const date=Timestamp.fromDate(new Date('2026-12-18T05:00:00Z'));
  let method='Dinheiro',writes=[];
  const query=name=>({name,where(){return this;},limit(){return this;},orderBy(){return this;},startAt(){return this;},endBefore(){return this;}});
  const collection=name=>({ ...query(name),doc(id){return {document:true,name,id};} });
  const store={id:'store',collection};
  const tx={
    async get(ref){
      if(ref.document)return {exists:false,data:()=>undefined};
      const rows=ref.name==='sales'?[{totalAmount:12,paymentMethod:method,isPaid:true,createdAt:date,storeId:'store'},
        {totalAmount:34,paymentMethod:'Cartão de débito',isPaid:true,createdAt:date,storeId:'store'}]:[];
      const docs=rows.map((data,i)=>({id:String(i),data:()=>data,updateTime:date}));
      return {docs,size:docs.length};
    },
    create(ref,data){writes.push({kind:'create',ref,data});},
    set(ref,data){writes.push({kind:'set',ref,data});}
  };
  const db={collection,runTransaction:async(fn,options)=>{assert.equal(options.maxAttempts,1);return fn(tx);}};
  Object.defineProperty(admin,'firestore',{value:()=>db,configurable:true});
  shared.authorize=async()=>({store,role:'admin'});
  admission.destination=()=> 'store-connect-hml';
  admission.requireAdmission=async()=>{};
  const base={schemaVersion:1,scope:{projectId:'store-connect-hml',uid:'user',storeId:'store'},businessDate:'2026-12-18',timezonePolicy:POLICY};
  const request=data=>({auth:{uid:'user'},app:{},data});
  try{
    const view=await execute(request(base));
    assert.equal(view.summary.expectedCash,1200);assert.equal(view.opening,null);
    const command={...base,requestId:'check-one',kind:'reconciliation',countedCents:1200,note:'',
      expectedRevision:view.revision,expectedReferenceHash:view.referenceHash};
    assert.equal((await execute(request(command),true)).status,'committed');
    assert.equal(writes.length,2);assert.equal(writes[0].data.differenceCents,0);
    assert.equal(writes[0].data.summary.openingCents,0);assert.equal(writes[1].data.opening,null);
    writes=[];method='Não informado';
    const partial=await execute(request(base));
    assert.equal(partial.summary.expectedCash,null);
    await assert.rejects(execute(request({...command,expectedReferenceHash:partial.referenceHash}),true),
      error=>error.details?.reason==='cash-reference-incomplete');
    assert.equal(writes.length,0);
  }finally{
    if(own)Object.defineProperty(admin,'firestore',own);else delete admin.firestore;
    shared.authorize=oldAuthorize;admission.destination=oldDestination;admission.requireAdmission=oldRequire;
  }
});
