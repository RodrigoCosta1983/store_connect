import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/protected_web_operations.dart';
import 'package:store_connect/services/hml_pilot_checkout.dart';
import 'package:store_connect/services/sale_mutation_command.dart';
import 'pilot_web_transport_test.dart' show Harness, pilotScope;

Map<String,dynamic> draft(String kind) {
  if(kind.startsWith('product'))return protectedProductFields({
    'requestId':'original-product-request',if(kind=='productUpdate')'productId':'simple',
    'product':{'name':'Sintético','quantidade':3,'lotes':[]},
    if(kind=='productUpdate')'editContract':'simple-product-edit-1',
    if(kind=='productUpdate')'stockIntent':{'mode':'preserve'},
  });
  if(kind=='cash')return {'schemaVersion':1,'amountCents':500,'type':'Entrada',
    'category':'Outros','reason':'Sintético','occurredAtMs':1796000000000};
  if(kind=='debt')return {'schemaVersion':1,'amountCents':500,'customerId':'synthetic-customer','saleId':null};
  return {'schemaVersion':1,'items':[{'productId':'simple','quantity':1,'expectedUnitPriceCents':1000}],
    'expectedTotalCents':1000,'customerId':'synthetic-customer','notes':'',
    'installmentCount':2,'firstDueDate':'2026-12-01','utcOffsetMinutes':-180};
}
Map<String,dynamic> receipt(String kind,Map<String,dynamic> c)=>{
  'status':'confirmed','requestId':c['requestId'],
  if(kind=='deferred')'saleId':c['saleId'],
  if(kind=='deferred')'totalCents':c['expectedTotalCents'],
  if(kind.startsWith('product'))'success':true,
  if(kind.startsWith('product'))'productId':'simple',
};
void main(){
  for(final kind in ['deferred','cash','debt','productCreate','productUpdate']) {
    test('$kind uses existing protected query/send and acknowledges explicitly',()async{
      final h=Harness();Map<String,dynamic>? saved;
      h.effect=(n,e)async {final c=saleObject(e['command']);if(n.startsWith('pilot'))saved=receipt(kind,c);
        return saved??{'status':'not-recorded','requestId':c['requestId']};};
      final ops=ProtectedWebOperations(open:(_)async=>h.open());
      final result=await ops.run(pilotScope['storeId']!,kind,fields:draft(kind),
        expectedScope:pilotScope,isCurrent:()=>true);
      expect(result!['status'],'confirmed');
      final before=saleJson((await h.open().writer.pending())!['envelope']);
      final duplicate=await ops.run(pilotScope['storeId']!,kind,fields:draft(kind),isCurrent:()=>true);
      expect(duplicate!['requestId'],result['requestId']);
      expect(h.calls.where((c)=>(c['name'] as String).startsWith('pilot')).length,1);
      expect(saleJson((await h.open().writer.pending())!['envelope']),before);
      if(kind.startsWith('product'))expect(result['requestId'],'original-product-request');
      expect(await ops.acknowledge(pilotScope['storeId']!,kind,isCurrent:()=>true),true);
      expect(await h.open().writer.pending(),isNull);
    });
    test('$kind lost response preserves original command and recovery cannot resend',()async{
      final h=Harness();
      h.effect=(n,e)async {if(n.startsWith('pilot'))throw TimeoutException('synthetic');
        return {'status':'not-recorded','requestId':e['command']['requestId']};};
      final ops=ProtectedWebOperations(open:(_)async=>h.open());
      await expectLater(ops.run(pilotScope['storeId']!,kind,fields:draft(kind),isCurrent:()=>true),throwsA(isA<TimeoutException>()));
      final command=saleJson((await h.open().writer.pending())!['envelope']);
      await expectLater(ops.run(pilotScope['storeId']!,kind,isCurrent:()=>true,recoverOnly:true),throwsStateError);
      await expectLater(ops.acknowledge(pilotScope['storeId']!,kind,isCurrent:()=>true),throwsStateError);
      expect(saleJson((await h.open().writer.pending())!['envelope']),command);
      expect(h.calls.where((c)=>(c['name'] as String).startsWith('pilot')).length,1);
    });
  }
  test('legacy store returns without preparing identities or invoking protected endpoints',()async{
    final h=Harness()..root={};final ops=ProtectedWebOperations(open:(_)async=>h.open());
    expect(await ops.run(pilotScope['storeId']!,'cash',fields:draft('cash'),isCurrent:()=>true),isNull);
    expect(h.calls,isEmpty);expect(h.store.values,isEmpty);
  });
  test('wrong session or scope blocks before a command is created',()async{
    final h=Harness(),ops=ProtectedWebOperations(open:(_)async=>h.open());
    await expectLater(ops.run(pilotScope['storeId']!,'cash',fields:draft('cash'),isCurrent:()=>false),throwsStateError);
    await expectLater(ops.run(pilotScope['storeId']!,'cash',fields:draft('cash'),isCurrent:()=>true,
      expectedScope:{...pilotScope,'uid':'foreign'}),throwsStateError);
    expect(h.calls,isEmpty);expect(h.store.values,isEmpty);
  });
  test('protected Web has no offline route or split-pilot fallback',()async{
    final h=Harness(),ops=ProtectedWebOperations(open:(_)async=>h.open());
    for(final kind in ['offline','split'])await expectLater(ops.run(pilotScope['storeId']!,kind,isCurrent:()=>true),throwsStateError);
    expect(protectedWebEndpoints.contains('pilotOfflineV1'),false);
    expect(protectedWebEndpoints.contains('pilotSplitV1'),false);
    expect(h.calls,isEmpty);expect(await h.open().writer.pending(),isNull);
  });
  test('debt query cannot return a different customer result',()async{
    final h=Harness(),ops=ProtectedWebOperations(open:(_)async=>h.open());
    h.effect=(n,e)async {if(n.startsWith('pilot'))throw TimeoutException('synthetic');return {'status':'not-recorded','requestId':e['command']['requestId']};};
    await expectLater(ops.run(pilotScope['storeId']!,'debt',fields:draft('debt'),isCurrent:()=>true),throwsA(isA<TimeoutException>()));
    final count=h.calls.length;
    await expectLater(ops.run(pilotScope['storeId']!,'debt',recoverOnly:true,fields:{'customerId':'foreign'},isCurrent:()=>true),throwsStateError);
    expect(h.calls.length,count);
  });
}
