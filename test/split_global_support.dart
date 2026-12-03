import 'dart:async';
import 'package:store_connect/data/local/sale_mutation_store.dart';
import 'package:store_connect/services/web_split_checkout.dart';
import 'package:store_connect/services/offline_sale_command.dart';
import 'package:store_connect/models/sale_payment_allocation.dart';
const scope={'projectId':'demo-web-split','storeId':'shopA','uid':'owner'};
Map<String,dynamic> command(String id)=>offlineSaleCommand(id:id,scope:scope,products:[{'productId':'p','price':100,'quantity':1}],totalAmount:100,paymentMethod:'Misto',createdAt:DateTime.utc(2026),payments:const[SalePaymentAllocation('Dinheiro',5000),SalePaymentAllocation('Cartão de crédito',5000)]);
class MemoryAtomic implements AtomicSaleMutationStore {
 final Map<String,String> values;MemoryAtomic([Map<String,String>? values]):values=values??{};
 @override Future<String?> read(String k)async=>values[k];
 @override Future<List<String>> keys(String p)async=>values.keys.where((k)=>k.startsWith(p)).toList();
 @override Future<bool> compareAndSet(String k,String? old,String v)async{if(values[k]!=old)return false;values[k]=v;return true;}
 @override Future<SaleAtomicSnapshot> readSnapshot(SaleAtomicScope s)async=>SaleAtomicSnapshot({for(final k in s.keys)k:values[k]});
 @override Future<SaleAtomicCommit<T>> transact<T>(SaleAtomicScope s,SaleAtomicPlan<T> Function(SaleAtomicSnapshot) decide)async{final before=SaleAtomicSnapshot({for(final k in s.keys)k:values[k]}),p=decide(before);s.validate(p);values.addAll(p.writes);return SaleAtomicCommit(before,p);}
 @override Future<void> close()async{}
}
class FakeBackend {
 int writes=0,queries=0,stock=10;bool lost=false,alwaysMissing=false;
 final receipts=<String,Map<String,dynamic>>{};
 Future<Map<String,dynamic>> call(String endpoint,Map<String,dynamic> c)async{
  final id=c['requestId'] as String;
  if(endpoint=='getSplitPaymentSaleResultV1'){queries++;return alwaysMissing?{'status':'not-recorded','requestId':id,'canAutoResend':true}:receipts[id]??{'status':'not-recorded','requestId':id,'canAutoResend':true};}
  if(endpoint!='syncSplitPaymentSaleV1')throw StateError('No fallback');
  if(receipts[id]==null){writes++;stock--;receipts[id]={'status':'confirmed','requestId':id,'saleId':id,'totalCents':10000};}
  if(lost)throw TimeoutException('Synthetic response lost');return receipts[id]!;
 }
 WebSplitCheckout service(AtomicSaleMutationStore store,{Future<void> Function()? gate,Future<Map<String,dynamic>> Function()? current})=>WebSplitCheckout(store:store,scope:scope,currentScope:current??()async=>scope,gate:gate??()async{},noOldPending:()async{},call:call,querySingle:(c)async=>{'status':'not-recorded','requestId':c['requestId']});
}
