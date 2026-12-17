'use strict';
const {HttpsError}=require('firebase-functions/v2/https');
const {isDeepStrictEqual}=require('node:util');
function shape(v){
 if(!v||typeof v!=='object'||Array.isArray(v)||Object.keys(v).sort().join()!=='lotes,quantidade'||!Number.isSafeInteger(v.quantidade)||v.quantidade<0||!Array.isArray(v.lotes))throw new TypeError('Saldo original inválido.');
 return {quantidade:v.quantidade,lotes:v.lotes.map(l=>{
  if(!l||Object.keys(l).sort().join()!=='quantidade,validadeMs'||!Number.isSafeInteger(l.quantidade)||l.quantidade<0||!Number.isSafeInteger(l.validadeMs))throw new TypeError('Lote original inválido.');
  return {quantidade:l.quantidade,validadeMs:l.validadeMs};
 })};
}
function validate(v){
 if(v?.mode==='preserve'&&Object.keys(v).join()==='mode')return {mode:'preserve'};
 if(v?.mode==='replace'&&Object.keys(v).sort().join()==='expected,mode')return {mode:'replace',expected:shape(v.expected)};
 throw new TypeError('Intenção de estoque explícita é obrigatória.');
}
function assertStockIntent(current,intent){
 if(intent.mode==='preserve')return;
 let value;try{
  value={quantidade:current.quantidade,lotes:(current.lotes||[]).map(l=>{
   if(Object.keys(l).some(k=>!['quantidade','validade'].includes(k))||typeof l.validade?.toMillis!=='function')throw Error();
   return {quantidade:l.quantidade,validadeMs:l.validade.toMillis()};
  })};value=shape(value);
 }catch(_){throw new HttpsError('failed-precondition','Estoque exige revisão; os lotes atuais foram preservados.',{reason:'stock-baseline-unrepresentable'});}
 if(!isDeepStrictEqual(value,intent.expected))throw new HttpsError('aborted','Estoque mudou em outro acesso. Reabra o produto antes de ajustar.',{reason:'product-stock-conflict'});
}
const stockWrite=(intent,quantidade,lotes)=>intent.mode==='preserve'?{}:{quantidade,lotes};
module.exports={validate,assertStockIntent,stockWrite};
