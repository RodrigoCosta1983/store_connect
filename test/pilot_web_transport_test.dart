import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/data/local/sale_mutation_store.dart';
import 'package:store_connect/data/local/variant_intent_store.dart';
import 'package:store_connect/services/commercial_checkout_legacy_guard.dart';
import 'package:store_connect/services/hml_pilot_checkout.dart';
import 'package:store_connect/services/pilot_simple_writer.dart';
import 'package:store_connect/services/sale_mutation_command.dart';

class MemoryIntents implements AtomicSaleMutationStore, VariantIntentStore {
  final values=<String,String>{};
  @override Future<String?> read(String key) async=>values[key];
  @override Future<List<String>> keys(String prefix) async=>values.keys.where((k)=>k.startsWith(prefix)).toList();
  @override Future<bool> compareAndSet(String key,String? expected,String value) async {
    if(values[key]!=expected)return false;values[key]=value;return true;
  }
  @override Future<SaleAtomicSnapshot> readSnapshot(SaleAtomicScope scope) async=>SaleAtomicSnapshot({for(final k in scope.keys)k:values[k]});
  @override Future<SaleAtomicCommit<T>> transact<T>(SaleAtomicScope scope,SaleAtomicPlan<T> Function(SaleAtomicSnapshot) decide) async {
    // Same synchronous atomic decision boundary as IndexedDB, no interleaving.
    final before=SaleAtomicSnapshot({for(final k in scope.keys)k:values[k]});
    final plan=decide(before);scope.validate(plan);values.addAll(plan.writes);return SaleAtomicCommit(before,plan);
  }
  @override Future<void> close() async {}
}
const pilotScope={'projectId':'demo-pilot-web','uid':'synthetic-owner','storeId':'synthetic-store'};
Map<String,dynamic> fields()=>{'schemaVersion':2,'origin':'online','saleKind':'instant',
  'items':[{'productId':'simple','quantity':1,'expectedUnitPriceCents':1000}],
  'expectedTotalCents':1000,'paymentMethod':'PIX','notes':'','customerId':null};
Map<String,dynamic> cap()=>{'scope':pilotScope,'contract':pilotSimpleContract,'state':'protected','epoch':2,'backendRequired':true,'newEffectsAllowed':true};
class Harness {
  final store=MemoryIntents();
  Map<String,dynamic> policy=cap(),root={'pilotSimpleWriterContract':pilotSimpleContract},scope={...pilotScope};
  final calls=<Map<String,dynamic>>[];
  Future<Map<String,dynamic>> Function(String,Map<String,dynamic>)? effect;
  PilotWebRouter open() {
    final writer=PilotSimpleWriter(store:store,scope:pilotScope,currentScope:()async=>scope,
      requireNoLegacyPending:()async{},call:(name,command) async {
        calls.add({'name':name,'payload':jsonDecode(jsonEncode(command))});
        if(effect!=null)return effect!(name,command);
        final c=saleObject(command['command']);
        return name=='pilotInstantV1'?{'status':'confirmed','saleId':c['saleId'],'totalCents':1000,'replayed':false}:
          {'status':'not-recorded','saleId':c['saleId'],'definitive':false};
      });
    return PilotWebRouter(writer:writer,readStore:()async=>root,capabilities:()async=>policy,close:()async{});
  }
}
void main(){
  test('first send freezes original command, unique identity and CAS epoch in existing pilot envelope',()async{
    final h=Harness(),router=h.open(),draft=fields();
    final result=await router.submit('instant',draft,preferredSaleId:'single-sale',acknowledgeConfirmed:false);
    draft['paymentMethod']='Dinheiro';h.policy['epoch']=9;
    expect(result!['saleId'],'single-sale');expect(h.calls.map((c)=>c['name']),['getPilotInstantResultV1','pilotInstantV1']);
    final envelope=(await router.writer.pending())!['envelope'];
    expect(envelope['policyEpoch'],2);expect(envelope['command']['requestId'],'single-sale');
    expect(envelope['command']['saleId'],'single-sale');expect(envelope['command']['paymentMethod'],'PIX');
    expect(h.calls[0]['payload'],h.calls[1]['payload']);
    expect(readCommercialSaleFamily(h.store.values[router.writer.family])!['state'],'active');
  });
  test('uncertain response survives reconstruction and recovery never resends after not-recorded',()async{
    final h=Harness();h.effect=(name,e)async {
      if(name=='pilotInstantV1')throw TimeoutException('synthetic lost response');
      return {'status':'not-recorded','saleId':e['command']['saleId'],'definitive':false};
    };
    await expectLater(h.open().submit('instant',fields(),preferredSaleId:'original'),throwsA(isA<TimeoutException>()));
    final before=(await h.open().writer.pending())!['envelope'];h.policy['epoch']=20;
    for(var i=0;i<2;i++)await expectLater(h.open().submit('instant',fields()),throwsStateError);
    expect(h.calls.where((c)=>c['name']=='pilotInstantV1'),hasLength(1));
    expect(h.calls.every((c)=>saleJson(c['payload'])==saleJson(before)),true);
    expect((await h.open().writer.pending())!['status'],'unknown');
  });
  test('paused gates forbid new sales but allow lookup of an already committed original receipt',()async{
    final h=Harness();await h.open().submit('instant',fields(),preferredSaleId:'original',acknowledgeConfirmed:false);
    h.policy={...cap(),'state':'paused','newEffectsAllowed':false,'epoch':3};
    expect((await h.open().recoverOnly(expectedKind:'instant',acknowledge:false))['saleId'],'original');
    await h.open().writer.acknowledge(expectedRequestId:'original');
    await expectLater(h.open().submit('instant',fields()),throwsStateError);
    expect(h.calls.where((c)=>c['name']=='pilotInstantV1'),hasLength(1));
  });
  test('disabled writes and a capability for another store cannot prepare or send',()async{
    for(final policy in [{...cap(),'newEffectsAllowed':false},{...cap(),'scope':{...pilotScope,'storeId':'foreign'}}]){
      final h=Harness()..policy=policy;
      await expectLater(h.open().submit('instant',fields()),throwsStateError);
      expect(h.calls,isEmpty);expect(await h.open().writer.pending(),isNull);
    }
  });
  test('a permanent marker observation prevents legacy fallback after deletion or network failure',()async{
    final h=Harness(),router=h.open();expect(await router.protected(),true);
    h.root={};await expectLater(h.open().protected(),throwsStateError);expect(h.calls,isEmpty);
    h.root={'pilotSimpleWriterContract':'invalid-contract'};await expectLater(h.open().protected(),throwsStateError);
  });
  test('ordinary legacy stores do not invoke pilot capability or writer',()async{
    final h=Harness()..root={};final router=h.open();
    expect(await router.protected(),false);expect(await router.submit('instant',fields()),isNull);
    expect(h.calls,isEmpty);expect(h.store.values,isEmpty);
  });
  test('changing draft or account never substitutes an uncertain original command',()async{
    final h=Harness();h.effect=(n,e)async=>{'status':'not-recorded','saleId':e['command']['saleId'],'definitive':false};
    await expectLater(h.open().submit('instant',fields()),throwsStateError);
    final original=h.store.values[h.open().writer.key],count=h.calls.length;
    await expectLater(h.open().submit('instant',{...fields(),'notes':'different purchase'}),throwsStateError);
    h.scope={...pilotScope,'uid':'another-user'};
    await expectLater(h.open().recoverOnly(expectedKind:'instant'),throwsStateError);
    expect(h.calls,hasLength(count));expect(h.store.values[h.open().writer.key],original);
  });
  test('the existing family lock prevents a simultaneous F10 and protected simple sale',()async{
    final h=Harness(),router=h.open();final writer=router.writer;
    // Establish the normal security observation before measuring the conflict.
    // The entire store must then remain identical when the active family blocks.
    expect(await router.protected(),true);
    expect(h.store.values[router.markerKey],pilotSimpleContract);
    h.store.values[writer.family]=sealCommercialSaleFamily(pilotScope,'instant','variant-sale','variant-reference','active');
    final before={...h.store.values};
    await expectLater(h.open().submit('instant',fields()),throwsStateError);
    expect(h.calls,isEmpty);expect(h.store.values,before);
  });
  test('unrecognized legacy pending evidence blocks new preparation without changing its bytes',()async{
    final store=MemoryIntents(),variants=MemoryIntents();
    store.values['old-web-intent']=saleJson({'scope':pilotScope,'state':'unknown','saleId':'preserved'});
    final before={...store.values};
    await expectLater(requireNoOldWebIntent(pilotScope,store,variants),throwsStateError);
    expect(store.values,before);
  });
  test('a malformed confirmed receipt never clears the unknown operation or the family lock',()async{
    final h=Harness();h.effect=(n,e)async=>n=='pilotInstantV1'?{'status':'confirmed','saleId':'foreign','totalCents':1000}:
      {'status':'not-recorded','saleId':e['command']['saleId'],'definitive':false};
    await expectLater(h.open().submit('instant',fields()),throwsStateError);
    expect((await h.open().writer.pending())!['status'],'unknown');
    expect(readCommercialSaleFamily(h.store.values[h.open().writer.family])!['state'],'active');
  });
  test('acknowledgement archives only the matching terminal receipt and releases its lock atomically',()async{
    final h=Harness(),router=h.open();await router.submit('instant',fields(),preferredSaleId:'original',acknowledgeConfirmed:false);
    await expectLater(router.writer.acknowledge(expectedRequestId:'foreign'),throwsStateError);
    expect(readCommercialSaleFamily(h.store.values[router.writer.family])!['state'],'active');
    await router.writer.acknowledge(expectedRequestId:'original');
    expect(await router.writer.pending(),isNull);
    expect(h.store.values.keys.where((k)=>k.contains(':resolved:')),hasLength(1));
    expect(readCommercialSaleFamily(h.store.values[router.writer.family])!['state'],'idle');
  });
}
