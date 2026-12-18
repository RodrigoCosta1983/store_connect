"use strict";
const test=require('node:test');
const assert=require('node:assert/strict');
const {Timestamp}=require('firebase-admin/firestore');
const {projection}=require('../../f15/cash/cashDayV1');
const date=Timestamp.fromDate(new Date('2026-12-18T05:00:00Z'));
function fixture(sales=[],flows=[],failure=false){
  const docs=(rows)=>rows.map((data,i)=>({id:String(i),data:()=>data,updateTime:date}));
  const store={id:'store',collection(name){return {name,where(){return this;},limit(){return this;}};}};
  const tx={async get(query){if(failure)throw Error('read failed');
    const rows=docs(query.name==='sales'?sales:flows);return {docs:rows,size:rows.length};}};
  return (head={revision:0})=>projection(tx,store,{businessDate:'2026-12-18',scope:{projectId:'store-connect-hml'}},head);
}
const sale=(totalAmount,paymentMethod)=>({totalAmount,paymentMethod,isPaid:true,createdAt:date,storeId:'store'});
test('complete day without declaration uses zero and separates payment methods',async()=>{
  const head={revision:0};const {summary}=await fixture([sale(12,'Dinheiro'),sale(10,'Cartão de débito'),sale(24,'Cartão de débito'),sale(5,'PIX')])(head);
  assert.equal(summary.openingCents,0);assert.equal(summary.netCash,1200);assert.equal(summary.expectedCash,1200);
  assert.equal(summary.sales['Cartão de débito'],3400);assert.equal(summary.sales.PIX,500);
  assert.deepEqual(head,{revision:0});
});
test('declared opening is preserved',async()=>{
  const {summary}=await fixture([sale(12,'Dinheiro')])({revision:1,opening:{cents:5000}});
  assert.equal(summary.openingCents,5000);assert.equal(summary.expectedCash,6200);
});
test('unclassified movements keep missing opening and expected unknown',async()=>{
  const {summary}=await fixture([sale(12,'Dinheiro')],[{amount:3,type:'Entrada',createdAt:date}])();
  assert.equal(summary.openingCents,null);assert.equal(summary.netCash,null);assert.equal(summary.expectedCash,null);
});
test('read failure and invalid sources are never converted to zero',async()=>{
  await assert.rejects(fixture([],[],true)(),/read failed/);
  await assert.rejects(fixture([{...sale(12,'Dinheiro'),isPaid:false}])());
});
test('declared opening survives incomplete physical classification',async()=>{
  const {summary}=await fixture([sale(12,'Não informado')])({revision:1,opening:{cents:5000}});
  assert.equal(summary.openingCents,5000);assert.equal(summary.expectedCash,null);
});
