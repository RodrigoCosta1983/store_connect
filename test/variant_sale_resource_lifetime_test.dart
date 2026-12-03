import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/services/variant_product_registration.dart';
import 'package:store_connect/services/pharmacy_pending_guard.dart';
import 'pilot_web_transport_test.dart' show MemoryIntents;

const scope={'projectId':'demo-pilot-web','storeId':'synthetic-store','uid':'synthetic-owner'};
class LifecycleStore extends MemoryIntents {
  bool closed=false;
  int closes=0;
  void check(){if(closed)throw Exception('InvalidStateError: database connection is closing.');}
  @override Future<List<String>> keys(String prefix) async {check();return super.keys(prefix);}
  @override Future<String?> read(String key) async {check();return super.read(key);}
  @override Future<void> close() async {closed=true;closes++;}
}
VariantSaleChoice choice()=>VariantSaleChoice(scope:scope,productId:'shirt',variantId:'blue-small',
  name:'Camiseta — Cor: Azul · Tamanho: P',unitPriceCents:1000,availableQuantity:5,epoch:3,
  admissionContract:'f10-independent-online-1',saleSchemaVersion:5,features:const ['mixed','split','deferred']);

void main(){
  test('real opener keeps resources alive through the production queue guard and closes once',() async {
    final registration=LifecycleStore(),sales=LifecycleStore(),calls=<String>[];
    final origin=VariantProductRegistration(store:registration,scope:scope,currentScope:()async=>scope,
      newOperationGuard:()=>inspectPharmacyBrowserQueues(scope,borrowedSales:sales,borrowedVariants:registration,sdkHasPendingWrites:()async=>false),
      call:(name,data)async{calls.add(name);return {'status':name=='getVariantSaleResultV1'?'not-recorded':'confirmed',
        'saleId':data['saleId'],'totalCents':1000};});
    final access=await VariantSaleAccess.open('synthetic-store',registrationFactory:(_)async=>origin,saleStoreFactory:()async=>sales);
    await access.prepare([VariantSaleLine(choice(),1)],'Dinheiro','');
    final result=await access.recover(allowSend:true);
    expect(result['status'],'confirmed');expect(calls,['getVariantSaleResultV1','confirmVariantSaleV1']);
    expect(registration.closed,false);expect(sales.closed,false);
    await access.close();await access.close();
    expect(registration.closes,1);expect(sales.closes,1);
  });
  test('opening failure releases the borrowed registration resource without a commercial call',() async {
    final registration=LifecycleStore();
    final origin=VariantProductRegistration(store:registration,scope:scope,currentScope:()async=>scope,
      call:(_,__)async=>throw StateError('No call permitted'));
    await expectLater(VariantSaleAccess.open('synthetic-store',registrationFactory:(_)async=>origin,
      saleStoreFactory:()async=>throw StateError('Synthetic store unavailable')),throwsStateError);
    expect(registration.closes,1);
  });
  test('existing protected pending intent still blocks preparation and remains byte-identical',() async {
    final registration=LifecycleStore(),sales=LifecycleStore(),calls=<String>[];
    registration.values['protected-original']=jsonEncode({'scope':scope,'status':'unknown','command':{'saleId':'original'}});
    final before=Map<String,String>.of(registration.values);
    final origin=VariantProductRegistration(store:registration,scope:scope,currentScope:()async=>scope,
      newOperationGuard:()=>inspectPharmacyBrowserQueues(scope,borrowedSales:sales,borrowedVariants:registration,sdkHasPendingWrites:()async=>false),
      call:(name,data)async {calls.add(name);return {};});
    final access=await VariantSaleAccess.open('synthetic-store',registrationFactory:(_)async=>origin,saleStoreFactory:()async=>sales);
    await expectLater(access.prepare([VariantSaleLine(choice(),1)],'Dinheiro',''),throwsStateError);
    expect(calls,isEmpty);expect(sales.values,isEmpty);expect(registration.values,before);
    await access.close();
  });
}
