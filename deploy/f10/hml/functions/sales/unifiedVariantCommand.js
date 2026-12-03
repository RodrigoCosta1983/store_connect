"use strict";
const core=require("../products/productVariantsC1").localMutationSupport;
const contract=require("./saleV2Contract"),f10=require("../products/f10Admission"),{normalizeSalePayments}=require("./splitPaymentBreakdown");
const {planDeferredInstallments}=require("./createDeferredSaleV1");
function parse(raw){
 contract.keys(raw,["schemaVersion","requestId","saleId","scope","origin","saleKind","items","expectedTotalCents","paymentMethod","payments","notes","customerId","deferred","f10Admission"],
 ["schemaVersion","requestId","saleId","scope","origin","saleKind","items","expectedTotalCents","paymentMethod","notes","customerId","deferred","f10Admission"]);
 if(raw.schemaVersion!==5||raw.origin!=="online"||!["instant","deferred"].includes(raw.saleKind)||core.stableId(raw.requestId)!==core.stableId(raw.saleId)||
    raw.requestId.length>128||!Array.isArray(raw.items)||!raw.items.length||raw.items.length>100||typeof raw.notes!=="string"||raw.notes.length>2048)throw new TypeError("Invalid unified sale.");
 const seen=new Set();let total=0;
 const items=raw.items.map(i=>{const variant=Object.hasOwn(i,"variantId");contract.keys(i,variant?["productId","variantId","quantity","expectedUnitPriceCents"]:["productId","quantity","expectedUnitPriceCents"]);
 const productId=core.stableId(i.productId),variantId=variant?core.stableId(i.variantId):null,key=JSON.stringify([productId,variantId]);if(seen.has(key))throw new TypeError("Duplicate item.");seen.add(key);
 const quantity=contract.integer(i.quantity,true),price=contract.integer(i.expectedUnitPriceCents,variant);total=contract.integer(total+contract.integer(quantity*price));return{productId,...(variant?{variantId}:{}),quantity,expectedUnitPriceCents:price};
 }).sort((a,b)=>JSON.stringify([a.productId,a.variantId??null]).localeCompare(JSON.stringify([b.productId,b.variantId??null])));
 if(total!==raw.expectedTotalCents||total<=0||total>100000000000||!items.some(i=>i.variantId))throw new TypeError("Invalid unified total.");
 let payments;
 if(raw.saleKind==="deferred"){
  core.stableId(raw.customerId);contract.keys(raw.deferred,["installmentCount","firstDueDate","utcOffsetMinutes"]);
  const d=raw.deferred;if(raw.paymentMethod!=="A prazo"||raw.payments!==undefined||!Number.isInteger(d.installmentCount)||d.installmentCount<1||d.installmentCount>12||
     !Number.isInteger(d.utcOffsetMinutes)||Math.abs(d.utcOffsetMinutes)>840||typeof d.firstDueDate!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(d.firstDueDate))throw new TypeError("Invalid deferred plan.");
  planDeferredInstallments({...d,expectedTotalCents:total});
 }else{
  if(raw.customerId!==null||raw.deferred!==null||!["Dinheiro","PIX","Cartão de crédito","Cartão de débito","Misto"].includes(raw.paymentMethod))throw new TypeError("Invalid payment.");
  payments=normalizeSalePayments(raw.paymentMethod,raw.payments,total);
 }
 return core.canonical({...raw,scope:core.scopeOf(raw.scope),items,f10Admission:f10.token(raw.f10Admission),...(payments?{payments}:{})});
}
module.exports={parse};
