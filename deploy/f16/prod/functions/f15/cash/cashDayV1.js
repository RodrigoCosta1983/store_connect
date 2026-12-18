"use strict";
// HML-only extension. All financial reads and the immutable check commit share
// one server transaction; no commercial writer or day counter is required.
const admin = require('firebase-admin');
const {onCall} = require('firebase-functions/v2/https');
const {Timestamp,FieldValue,FieldPath} = require('firebase-admin/firestore');
const c = require('../sales/saleV2Contract');
const shared = require('../sales/commercialOperationContext');
const {createHash,randomInt} = require('node:crypto');
const POLICY='sao-paulo-iana-v1';
const METHODS=['Dinheiro','PIX','Cartão de crédito','Cartão de débito'];
const fail=(reason,code='failed-precondition')=>shared.fail(reason,code);
const own=(o,k)=>Object.prototype.hasOwnProperty.call(o,k);
function plain(v) {
  if (v instanceof Timestamp) return {seconds:v.seconds,nanoseconds:v.nanoseconds};
  if (Array.isArray(v)) return v.map(plain);
  if(v && typeof v==='object')return Object.fromEntries(Object.keys(v).sort().map(k=>[k,plain(v[k])]));
  return v;
}
const hash=v=>createHash('sha256').update(JSON.stringify(plain(v))).digest('hex');
function integer(v){try{return c.integer(v);}catch(_){fail('invalid-cash-cents','invalid-argument');}}
function cents(v){try{return c.priceCents(v);}catch(_){fail('invalid-financial-source');}}
function add(a,b){const v=a+b;if(!Number.isSafeInteger(v))fail('unsafe-cash-total');return v;}
function bounds(day) {
  if(typeof day!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(day))fail('invalid-business-date','invalid-argument');
  const first=new Date(day+'T00:00:00Z');
  if(!Number.isFinite(+first)||first.toISOString().slice(0,10)!==day||first.getUTCFullYear()<2000||first.getUTCFullYear()>2100)fail('invalid-business-date','invalid-argument');
  // Same frozen public-domain IANA Brazil rules as the existing Flutter period.
  // No dependence on device timezone or future Cloud runtime ICU updates.
  const rules=[[2000,2000,2,27,0,-3],[2000,2001,10,8,1,-2],[2001,2006,2,15,1,-3],[2002,2002,11,3,0,-2],[2003,2003,10,19,0,-2],[2004,2004,11,2,0,-2],[2005,2005,10,16,0,-2],[2006,2006,11,5,0,-2],[2007,2007,2,25,0,-3],[2007,2007,10,8,1,-2],[2008,2017,10,15,1,-2],[2008,2011,2,15,1,-3],[2012,2012,2,22,1,-3],[2013,2014,2,15,1,-3],[2015,2015,2,22,1,-3],[2016,2019,2,15,1,-3],[2018,2018,11,1,1,-2]];
  const wall=[];
  for(const [from,to,month,day,sunday,offset] of rules)for(let year=from;year<=to;year++){
    let time=Date.UTC(year,month-1,day);if(sunday)time+=(7-new Date(time).getUTCDay())%7*86400000;wall.push([time,offset]);
  }
  wall.sort((a,b)=>a[0]-b[0]);let offset=-2;
  const transitions=wall.map(([time,next])=>{const t=[time-offset*3600000,next];offset=next;return t;});
  const civil=ms=>{let current=-2;for(const [time,next] of transitions){if(ms<time)break;current=next;}return new Date(ms+current*3600000).toISOString().slice(0,10);};
  const startOf=d=>{
    const target=d.toISOString().slice(0,10);
    for(let h=1;h<=4;h++){const t=+d+h*3600000;if(civil(t)===target)return t;}
    fail('timezone-unresolved');
  };
  return [startOf(first),startOf(new Date(+first+86400000))];
}
function parse(raw,record) {
  try {
    const base=['schemaVersion','scope','businessDate','timezonePolicy'];
    const extras=record?['requestId','kind','countedCents','declaredOpeningCents','openingMovementId','note','expectedRevision','expectedReferenceHash']:['requestId','cursor'];
    c.keys(raw,[...base,...extras],base);c.keys(raw.scope,['projectId','uid','storeId']);
    if(raw.schemaVersion!==1||raw.timezonePolicy!==POLICY)throw new TypeError();
    bounds(raw.businessDate);
    const result={schemaVersion:1,scope:{projectId:c.id(raw.scope.projectId),uid:c.id(raw.scope.uid),storeId:c.id(raw.scope.storeId)},businessDate:raw.businessDate,timezonePolicy:POLICY};
    if(!record){if(own(raw,'requestId'))result.requestId=c.id(raw.requestId);if(own(raw,'cursor'))result.cursor=c.id(raw.cursor);return result;}
    if(!['openingDeclaration','reconciliation'].includes(raw.kind)||typeof raw.note!=='string'||raw.note.length>2048||
      !Number.isSafeInteger(raw.expectedRevision)||raw.expectedRevision<0||!/^\w{64}$/.test(raw.expectedReferenceHash||''))throw new TypeError();
    const amountKey=raw.kind==='openingDeclaration'?'declaredOpeningCents':'countedCents';
    const opposite=raw.kind==='openingDeclaration'?'countedCents':'declaredOpeningCents';
    if(own(raw,opposite)||!own(raw,amountKey)||raw.kind!=='openingDeclaration'&&own(raw,'openingMovementId'))throw new TypeError();
    const value=integer(raw[amountKey]);if(value>100000000000)throw new TypeError();
    return {...result,requestId:c.id(raw.requestId),kind:raw.kind,[amountKey]:value,
      ...(own(raw,'openingMovementId')?{openingMovementId:c.id(raw.openingMovementId)}:{}),note:raw.note,expectedRevision:raw.expectedRevision,expectedReferenceHash:raw.expectedReferenceHash};
  }catch(e){if(e instanceof TypeError)fail('invalid-cash-check-command','invalid-argument');throw e;}
}
const admission=require('./f15Admission');
function destination(){return admission.destination();}
function row(snapshot){return {id:snapshot.id,data:snapshot.data(),version:snapshot.updateTime};}
async function projection(tx,store,input,head) {
  const [start,end]=bounds(input.businessDate),items=new Map();
  for(const [collection,field] of [['sales','createdAt'],['cash_flow','occurredAt'],['cash_flow','createdAt']]){
    const snap=await tx.get(store.collection(collection).where(field,'>=',Timestamp.fromMillis(start)).where(field,'<',Timestamp.fromMillis(end)).limit(5001));
    if(snap.size>5000)fail('cash-day-read-limit');
    for(const d of snap.docs){const data=d.data();const date=collection==='sales'?data.createdAt:(data.source==='manual'?data.occurredAt:data.createdAt);
      if(!(date instanceof Timestamp))fail('cash-source-date-missing');
      if(date.toMillis()<start||date.toMillis()>=end)continue;
      items.set(collection+'/'+d.id,{...row(d),collection,date});
    }
  }
  const sources=[...items.values()].sort((a,b)=>(a.collection+'/'+a.id).localeCompare(b.collection+'/'+b.id));
  const receiptRefs=sources.filter(f=>f.collection==='cash_flow'&&(f.id.startsWith('debt-payment-v1-')||own(f.data,'paymentMethod'))).map(f=>store.collection('auditLogs').doc(f.id));
  const receipts=new Map();
  for(let i=0;i<receiptRefs.length;i+=200){for(const r of await tx.getAll(...receiptRefs.slice(i,i+200)))receipts.set(r.id,r);}
  const summary={sales:Object.fromEntries([...METHODS,'Fiado','Não classificado'].map(m=>[m,0])),totalSales:0,debtReceived:0,cashSales:0,cashDebt:0,otherCashIn:0,cashOut:0,unclassifiedMovements:0,openingCents:head?.opening?.cents??null,expectedCash:null,netCash:null,lateMovements:false,allDevicesSynced:false};
  for(const field of ['debtByMethod','manualInByMethod','manualOutByMethod'])summary[field]=Object.fromEntries([...METHODS,'Não classificado'].map(m=>[m,0]));
  const audit=[];let physical=true,linked=false;
  for(const f of sources){
    const d=f.data;
    if(d.status!=null&&d.status!=='confirmed'||d.state!=null&&d.state!=='confirmed'||d.storeId!=null&&d.storeId!==store.id)fail('cash-source-not-confirmed');
    const recorded=d.syncedAt??d.createdAt;if(recorded instanceof Timestamp&&recorded.toMillis()>=end)summary.lateMovements=true;
    if(f.collection==='sales'){
      const amount=cents(d.totalAmount),deferred=['Fiado','A prazo','Parcelado','Crediário'].includes(d.paymentMethod);
      if(d.totalCents!=null&&d.totalCents!==amount||!deferred&&d.isPaid!==true)fail('cash-sale-inconsistent');
      let parts;
      if(d.paymentMethod==='Misto'){
        if(!Array.isArray(d.payments)||d.payments.length<2||d.payments.length>4)fail('cash-sale-inconsistent');
        const seen=new Set();let total=0;
        parts=d.payments.map(p=>{c.keys(p,['method','amountCents']);if(!METHODS.includes(p.method)||seen.has(p.method)||!Number.isSafeInteger(p.amountCents)||p.amountCents<=0)fail('cash-sale-inconsistent');seen.add(p.method);total=add(total,p.amountCents);return p;});
        if(total!==amount)fail('cash-sale-inconsistent');
      }else{
        if(d.payments!=null)fail('cash-sale-inconsistent');
        parts=[{method:deferred?'Fiado':METHODS.includes(d.paymentMethod)?d.paymentMethod:'Não classificado',amountCents:amount}];
      }
      summary.totalSales=add(summary.totalSales,amount);
      for(const p of parts){summary.sales[p.method]=add(summary.sales[p.method],p.amountCents);if(p.method==='Dinheiro')summary.cashSales=add(summary.cashSales,p.amountCents);if(p.method==='Não classificado')physical=false;}
      continue;
    }
    const amount=cents(d.amount);if(!['Entrada','Saída'].includes(d.type))fail('cash-movement-inconsistent');
    const debt=f.id.startsWith('debt-payment-v1-');let method=null;
    if(debt||own(d,'paymentMethod')){
      const receipt=receipts.get(f.id);if(!receipt?.exists)fail('cash-receipt-missing');
      const r=receipt.data(),command=r.command;
      if(!command||!['admin','gerente','operador','caixa','vendedor'].includes(r.role)||r.storeId!==store.id||r.actorUid!==command.scope?.uid||command.scope?.storeId!==store.id||command.scope?.projectId!==input.scope.projectId||r.result?.status!=='confirmed'||typeof r.result.replayed!=='boolean'||r.result.requestId!==command.requestId||command.amountCents!==amount)fail('cash-receipt-inconsistent');
      const ordered=debt?require('../sales/receiveDebtPaymentV1').parseCommand(command):require('../sales/createManualCashV1').parseCommand(command);
      const commandHash=debt?createHash('sha256').update(JSON.stringify(ordered)).digest('hex'):c.hash(ordered);
      if(r.requestHash!==commandHash||r.protocol!==(debt?'receiveDebtPaymentV1':'createManualCashV1')||f.id!==(debt?'debt-payment-v1-':'manual-cash-v1-')+c.hash(command.requestId))fail('cash-receipt-inconsistent');
      if(debt){
        if(r.schemaVersion!==1||r.cashFlowId!==f.id||d.type!=='Entrada'||r.result.amountCents!==amount||!Number.isSafeInteger(r.result.remainingDebtCents)||r.result.remainingDebtCents<0||!Array.isArray(r.result.applied))fail('cash-debt-inconsistent');
        let applied=0;const seen=new Set();
        for(const p of r.result.applied){
          try{c.keys(p,['saleId','installmentIndex','amountCents']);c.id(p.saleId);}catch(_){fail('cash-debt-inconsistent');}
          if(p.saleId.length>128||p.installmentIndex!==null&&(!Number.isSafeInteger(p.installmentIndex)||p.installmentIndex<0)||
            command.saleId!==null&&command.saleId!==p.saleId||seen.has(p.saleId+'/'+p.installmentIndex)||!Number.isSafeInteger(p.amountCents)||p.amountCents<=0)fail('cash-debt-inconsistent');
          seen.add(p.saleId+'/'+p.installmentIndex);
          applied=add(applied,p.amountCents);
        }
        if(applied!==amount)fail('cash-debt-inconsistent');
      }else if(command.type!==d.type||r.result.cashFlowId!==f.id||command.occurredAtMs!==f.date.toMillis()||command.reason!==d.reason||command.category!==d.category||d.source!=='manual'||d.operatorUid!==r.actorUid)fail('cash-manual-inconsistent');
      if(own(d,'paymentMethod')){if(command.paymentMethod!==d.paymentMethod||!METHODS.includes(d.paymentMethod))fail('cash-method-inconsistent');method=d.paymentMethod;}
      else if(own(command,'paymentMethod'))fail('cash-method-inconsistent');
      audit.push(row(receipt));
    }
    if(debt)summary.debtReceived=add(summary.debtReceived,amount);
    const group=debt?'debtByMethod':d.type==='Entrada'?'manualInByMethod':'manualOutByMethod',methodKey=method??'Não classificado';
    summary[group][methodKey]=add(summary[group][methodKey],amount);
    if(!method){summary.unclassifiedMovements=add(summary.unclassifiedMovements,amount);physical=false;}
    else if(method==='Dinheiro'){
      if(head?.opening?.movementId===f.id){if(debt||d.type!=='Entrada'||amount!==head.opening.cents)fail('opening-movement-inconsistent');linked=true;}
      else if(d.type==='Saída')summary.cashOut=add(summary.cashOut,amount);
      else if(debt)summary.cashDebt=add(summary.cashDebt,amount);
      else summary.otherCashIn=add(summary.otherCashIn,amount);
    }
  }
  if(head?.opening?.movementId&&!linked)fail('opening-movement-unavailable');
  if(physical){if(summary.openingCents==null)summary.openingCents=0;summary.netCash=add(add(add(summary.cashSales,summary.cashDebt),summary.otherCashIn),-summary.cashOut);summary.expectedCash=add(summary.openingCents,summary.netCash);}
  const financialHash=hash({sources,audit,policy:POLICY});
  return {summary,financialHash,referenceHash:hash({financialHash,opening:head?.opening??null,revision:head?.revision??0,day:input.businessDate,policy:POLICY}),sources};
}
const recordId=input=>input.businessDate+':record:'+hash(input.requestId);
function wire(record){return {...record,recordedAtMs:record.recordedAt instanceof Timestamp?record.recordedAt.toMillis():null,recordedAt:undefined};}
async function protectedTransaction(db,action){
  return db.runTransaction(action,{maxAttempts:1});
}
async function execute(request,record=false){
  const project=destination();if(!request.auth?.uid)fail('authentication-required','unauthenticated');
  if(!request.app)fail('app-check-required','unauthenticated');
  const input=parse(request.data,record),db=admin.firestore();
  return protectedTransaction(db,async tx=>{
    const {store,role}=await shared.authorize(tx,db,request.auth,input.scope);
    await admission.requireAdmission(tx,db,store.id,project);
    const headRef=store.collection('cashChecks').doc('day:'+input.businessDate),headDoc=await tx.get(headRef),head=headDoc.data()??{revision:0};
    if(!Number.isSafeInteger(head.revision)||head.revision<0||head.opening!=null&&(!Number.isSafeInteger(head.opening.cents)||head.opening.cents<0))fail('cash-control-inconsistent');
    if(record||input.requestId){
      const saved=await tx.get(store.collection('cashChecks').doc(recordId(input)));
      if(saved.exists){const r=saved.data();if(r.actorUid!==request.auth.uid)fail('cash-result-access-denied','permission-denied');
        if(record&&r.commandHash!==hash(input))return {status:'identity-conflict',requestId:input.requestId};
        return {...wire(r),status:'confirmed',replayed:true};}
      if(!record)return {status:'not-recorded',requestId:input.requestId,definitive:false};
    }
    const view=await projection(tx,store,input,head);
    if(!record){
      let query=store.collection('cashChecks').orderBy(FieldPath.documentId()).startAt(input.businessDate+':record:').endBefore(input.businessDate+':record;').limit(21);
      if(input.cursor){if(!input.cursor.startsWith(input.businessDate+':record:'))fail('invalid-cash-cursor','invalid-argument');query=query.startAfter(input.cursor);}
      const history=await tx.get(query);
      const latest=head.lastCheckId?await tx.get(store.collection('cashChecks').doc(head.lastCheckId)):null;
      return {status:'ready',businessDate:input.businessDate,timezonePolicy:POLICY,revision:head.revision,referenceHash:view.referenceHash,financialHash:view.financialHash,summary:view.summary,
        opening:head.opening??null,history:history.docs.slice(0,20).map(d=>wire(d.data())),nextCursor:history.size>20?history.docs[19].id:null,
        latestCheck:latest?.exists?wire(latest.data()):null,
        movementsAfterCheck:!!head.lastFinancialHash&&head.lastFinancialHash!==view.financialHash,allDevicesSynced:false};
    }
    if(input.expectedRevision!==head.revision||input.expectedReferenceHash!==view.referenceHash)fail('cash-reference-changed');
    if(input.kind==='reconciliation'&&view.summary.expectedCash===null)fail('cash-reference-incomplete');
    let opening=head.opening??null;
    if(input.kind==='openingDeclaration'){
      if(opening)fail('opening-already-declared');
      opening={cents:input.declaredOpeningCents,movementId:input.openingMovementId??null,requestId:input.requestId};
      if(opening.movementId){
        const f=view.sources.find(f=>f.collection==='cash_flow'&&f.id===opening.movementId);
        if(!f||f.data.type!=='Entrada'||f.id.startsWith('debt-payment-v1-')||f.data.paymentMethod!=='Dinheiro'||cents(f.data.amount)!==opening.cents)fail('opening-movement-inconsistent');
      }
    }
    const nextRevision=add(head.revision,1),expected=view.summary.expectedCash;
    const profile=await tx.get(db.collection('users').doc(request.auth.uid));
    const name=profile.data()?.name;
    const saved={schemaVersion:1,status:'confirmed',requestId:input.requestId,kind:input.kind,businessDate:input.businessDate,timezonePolicy:POLICY,
      storeId:store.id,actorUid:request.auth.uid,role,operatorName:typeof name==='string'&&name.trim()?name.trim():null,
      commandHash:hash(input),revision:nextRevision,referenceHash:view.referenceHash,financialHash:view.financialHash,summary:view.summary,
      countedCents:input.kind==='reconciliation'?input.countedCents:null,declaredOpeningCents:input.kind==='openingDeclaration'?input.declaredOpeningCents:null,
      openingMovementId:input.openingMovementId??null,differenceCents:input.kind==='reconciliation'&&expected!=null?add(input.countedCents,-expected):null,
      note:input.note,allDevicesSynced:false,recordedAt:FieldValue.serverTimestamp()};
    tx.create(store.collection('cashChecks').doc(recordId(input)),saved);
    tx.set(headRef,{revision:nextRevision,opening,...(input.kind==='reconciliation'?{lastFinancialHash:view.financialHash,lastCheckId:recordId(input)}:head.lastFinancialHash?{lastFinancialHash:head.lastFinancialHash,lastCheckId:head.lastCheckId}:{})});
    // Server timestamp is resolved only by the subsequent readonly result call.
    return {status:'committed',requestId:input.requestId,commandHash:saved.commandHash};
  // Identity, expected revision and hash remain frozen on an ABORTED retry.
  });
}
module.exports={getCashDayStateV1:onCall(shared.options,r=>execute(r)),recordCashCheckV1:onCall(shared.options,r=>execute(r,true)),
  execute,parse,bounds,hash,POLICY,protectedTransaction,projection};

module.exports.getF15AdmissionV1=onCall(shared.options,async request=>{
  const project=destination();if(!request.app)fail('app-check-required','unauthenticated');
  const db=admin.firestore();return db.runTransaction(async tx=>{
    const {store}=await shared.authorize(tx,db,request.auth,request.data);
    return {enabled:await admission.admitted(tx,db,store.id,project),projectId:project,storeId:store.id};
  });
});
