// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:store_connect/data/local/app_database.dart';
import 'package:store_connect/data/local/offline_sales_repository.dart';
import 'package:store_connect/firebase/app_check_policy.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/services/native_sale_finalization.dart';
import 'package:store_connect/services/offline_sale_queue_sync.dart';
import 'package:store_connect/widgets/native_sale_completion.dart';

class WatchedRepository extends OfflineSalesRepository {
  final reads=<String>[], claims=<String>[];
  WatchedRepository(AppDatabase db):super(database:db);
  @override Future<String?> readCommand(String id) { reads.add(id); return super.readCommand(id); }
  @override Future<String?> claim(String id,DateTime now) { claims.add(id); return super.claim(id,now); }
}

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;late WatchedRepository repo;
  const scope={'projectId':'demo-hml-checkout-local','uid':'synthetic-user','storeId':'synthetic-store'};
  const heldStore='F1ediJCWm8kmUKy3vTK1';
  const heldIds=['offline_1795006575264650_9fec3ca23d186a54','offline_1795006616567478_a157754c513cb1f3'];
  setUp((){db=AppDatabase.offlineQueue(NativeDatabase.memory());repo=WatchedRepository(db);});
  tearDown(()async{await db.close();});
  Future<void> capture(String id,{Map<String,dynamic> origin=scope})async{
    await repo.validateStockAndSaveSale(localId:id,originScope:origin,storeId:origin['storeId'] as String,
      totalAmount:10,products:[{'productId':'synthetic-product','name':'Synthetic','quantity':1,'price':10}],
      paymentMethod:'Dinheiro',knownStockByProduct:{'synthetic-product':10});
  }
  OfflineSalesSyncService worker(OfflineSaleCall call,{Future<void> Function(Map<String,dynamic>)? refresh})=>
    OfflineSalesSyncService(repository:repo,activeScope:()async=>scope,call:call,refresh:refresh??(_)async{},requestFiscal:(_)async{});
  Future<NativeSaleOutcome> finish(OfflineSalesSyncService w,{bool online=true})=>
    finalizeCapturedNativeSale(localId:'current',repository:repo,worker:w,online:()async=>online);
  Map<String,dynamic> confirmed(Map<String,dynamic> c)=>{
    'status':'confirmed','requestId':c['requestId'],'saleId':c['saleId'],'totalCents':c['expectedTotalCents']};
  Future<Map<String,dynamic>> absent(String e,Map<String,dynamic> c)async=>{'status':'not-recorded','requestId':c['requestId']};

  test('HML explicit debug provider requires all three HML identities',(){
    expect(androidAppCheckProvider(debugBuild:false,environment:AppEnvironment.hml,flavor:'hml',
      projectId:'store-connect-hml',hmlDebugRequested:true),isA<AndroidDebugProvider>());
    for(final args in [
      (AppEnvironment.production,'prod','store-connect-app'),
      (AppEnvironment.hml,'prod','store-connect-hml'),
      (AppEnvironment.hml,'hml','store-connect-app')]){
      expect(()=>androidAppCheckProvider(debugBuild:false,environment:args.$1,flavor:args.$2,
        projectId:args.$3,hmlDebugRequested:true),throwsStateError);
    }
    expect(androidAppCheckProvider(debugBuild:false),isA<AndroidPlayIntegrityProvider>());
  });
  for(final state in ['pending','failed','unknown','syncing','confirmedRefreshPending']){
    test('both historical HML identities held before reads/claims in $state',()async{
      for(final id in heldIds){await capture(id,origin:{...scope,'storeId':heldStore});}
      await db.customStatement('UPDATE pending_sales SET status = ?', [state]);
      final before=await db.customSelect('SELECT * FROM pending_sales ORDER BY local_id').get();
      final commands=await db.customSelect('SELECT * FROM offline_sale_commands_v1 ORDER BY local_id').get();
      var calls=0;final w=worker((e,c)async{calls++;throw StateError('must not call');});
      expect((await w.syncPendingSales()).heldCount,2);
      expect((await w.recoverPendingReceipts()).heldCount,2);
      for(final id in heldIds){expect((await w.syncSale(id)).heldCount,1);}
      expect(calls,0);expect(repo.reads,isEmpty);expect(repo.claims,isEmpty);
      expect((await db.customSelect('SELECT * FROM pending_sales ORDER BY local_id').get()).map((r)=>r.data).toList(),before.map((r)=>r.data).toList());
      expect((await db.customSelect('SELECT * FROM offline_sale_commands_v1 ORDER BY local_id').get()).map((r)=>r.data).toList(),commands.map((r)=>r.data).toList());
    });
  }
  test('App Check rejected: unknown retained, no writer, original command intact',()async{
    await capture('current');final original=await repo.readCommand('current');final calls=<String>[];
    final w=worker((e,c)async{calls.add(e);throw FirebaseFunctionsException(code:'unauthenticated',message:'synthetic');});
    expect(await finish(w),NativeSaleOutcome.authOrPermission);
    expect(calls,['getOfflineSaleResultV1']);expect((await repo.getSale('current'))!.status,'unknown');
    expect(await repo.readCommand('current'),original);
    await w.syncSale('current');expect(calls.every((e)=>e=='getOfflineSaleResultV1'),true);
  });
  test('valid attestation simulated: one server-confirmed sale, only current intention',()async{
    await capture('historical');await capture('current');var writes=0;
    final w=worker((e,c)async{expect(c['saleId'],'current');if(e.startsWith('get'))return absent(e,c);writes++;return confirmed(c);});
    expect(await finish(w),NativeSaleOutcome.confirmed);await finish(w);expect(writes,1);
    expect((await repo.getSale('historical'))!.status,'pending');
  });
  test('offline capture: zero remote calls, original command and reserve preserved',()async{
    await capture('current');final original=await repo.readCommand('current');var calls=0;
    expect(await finish(worker((e,c)async{calls++;throw StateError('offline');}),online:false),NativeSaleOutcome.offlinePending);
    expect(calls,0);expect((await repo.getSale('current'))!.status,'pending');expect(await repo.readCommand('current'),original);
    expect(await repo.watchReservedQuantitiesByProduct(storeId:'synthetic-store').first,{'synthetic-product':1});
  });
  test('lost response after commit: same-ID receipt recovery, never another write',()async{
    await capture('current');var writes=0;Map<String,dynamic>? receipt;
    final w=worker((e,c)async{if(receipt!=null)return receipt!;if(e.startsWith('get'))return absent(e,c);
      writes++;receipt=confirmed(c);throw TimeoutException('synthetic response lost');});
    expect(await finish(w),NativeSaleOutcome.unknown);expect(writes,1);
    expect(await finish(w),NativeSaleOutcome.confirmed);expect(writes,1);
  });
  test('unknown with no receipt never resends',()async{
    await capture('current');final w=worker((e,c)async{throw TimeoutException('before query');});
    await finish(w);final calls=<String>[];
    expect(await finish(worker((e,c)async{calls.add(e);return absent(e,c);})),NativeSaleOutcome.unknown);
    expect(calls,['getOfflineSaleResultV1']);
  });
  test('confirmed sale survives local refresh failure and later same-ID recovery',()async{
    await capture('current');Map<String,dynamic>? receipt;var writes=0;
    Future<Map<String,dynamic>> call(String e,Map<String,dynamic> c)async{
      if(receipt!=null)return receipt!;if(e.startsWith('get'))return absent(e,c);writes++;return receipt=confirmed(c);}
    expect(await finish(worker(call,refresh:(_)async{throw StateError('cache');})),NativeSaleOutcome.confirmedCachePending);
    expect(await finish(worker(call)),NativeSaleOutcome.confirmed);expect(writes,1);
  });
  test('duplo processamento usa claim SQLite, nunca duplica writer',()async{
    await capture('current');final entered=Completer<void>(),release=Completer<void>();var writes=0;
    Future<Map<String,dynamic>> call(String e,Map<String,dynamic> c)async{
      if(!entered.isCompleted)entered.complete();await release.future;
      if(e.startsWith('get'))return absent(e,c);writes++;return confirmed(c);}
    final a=finish(worker(call));await entered.future;final b=await finish(worker(call));
    expect(b,NativeSaleOutcome.unknown);release.complete();expect(await a,NativeSaleOutcome.confirmed);expect(writes,1);
  });
  test('commercial rejection is never shown as confirmation',()async{
    await capture('current');final original=await repo.readCommand('current');
    final w=worker((e,c)async{if(e.startsWith('get'))return absent(e,c);
      throw FirebaseFunctionsException(code:'failed-precondition',message:'subscription-ineligible');});
    expect(await finish(w),NativeSaleOutcome.unknown);expect(await repo.readCommand('current'),original);
    expect((await repo.getSale('current'))!.status,isNot('synced'));
  });
  test('wrong session never invokes lookup or writer',()async{
    await capture('current');var calls=0;
    final w=OfflineSalesSyncService(repository:repo,activeScope:()async=>{...scope,'uid':'other'},
      call:(e,c)async{calls++;return confirmed(c);},refresh:(_)async{});
    expect(await finish(w),NativeSaleOutcome.unknown);expect(calls,0);
  });
  for(final outcome in NativeSaleOutcome.values){
    testWidgets('navigation and message: ${outcome.name}',(tester)async{
      var closed=0;
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:NativeSaleCompletion(outcome:outcome,onClose:(){closed++;}))));
      expect(find.text(outcome.message),findsOneWidget);
      final button=find.byType(FilledButton);expect(button,findsOneWidget);
      await tester.tap(button,warnIfMissed:false);await tester.pump();
      expect(closed,outcome==NativeSaleOutcome.sending?0:1);
      final pop=tester.widget<PopScope>(find.byType(PopScope));expect(pop.canPop,false);
    });
  }
  for(final outcome in [NativeSaleOutcome.confirmed,NativeSaleOutcome.unknown,NativeSaleOutcome.offlinePending]){
    testWidgets('modal closes only on acknowledgement, result reflects ${outcome.name}',(tester)async{
      bool? returned;
      await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(body:TextButton(
        onPressed:()async{ returned=await showModalBottomSheet<bool>(context:context,
          isDismissible:false,enableDrag:false,builder:(dialog)=>NativeSaleCompletion(
            outcome:outcome,onClose:()=>Navigator.of(dialog).pop(outcome.confirmed))); },
        child:const Text('open'))))));
      await tester.tap(find.text('open'));await tester.pumpAndSettle();
      expect(returned,isNull);expect(find.text(outcome.message),findsOneWidget);
      final dialog=tester.element(find.byType(NativeSaleCompletion));
      await Navigator.of(dialog).maybePop();await tester.pumpAndSettle();
      expect(find.byType(NativeSaleCompletion),findsOneWidget);expect(returned,isNull);
      await tester.tap(find.byType(FilledButton));await tester.pumpAndSettle();
      expect(find.byType(NativeSaleCompletion),findsNothing);expect(returned,outcome.confirmed);
    });
  }
}
