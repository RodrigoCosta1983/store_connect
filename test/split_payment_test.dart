// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/models/sale_payment_allocation.dart';
import 'package:store_connect/models/product_model.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/widgets/split_payment_dialog.dart';
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'package:store_connect/services/offline_sale_command.dart';
import 'package:store_connect/services/offline_sale_queue_sync.dart';
import 'package:store_connect/services/sale_mutation_command.dart';
import 'package:store_connect/services/android_checkout_cart.dart';
import 'package:store_connect/data/local/app_database.dart';
import 'package:store_connect/data/local/offline_sales_repository.dart';
import 'package:store_connect/data/local/sale_mutation_store_native.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'variant_sale_test.dart' as variant_fixture;
import 'package:store_connect/services/checkout_intention_reader.dart';
import 'package:store_connect/services/checkout_sale_preparation.dart';
import 'support/checkout_coordinator_fakes.dart';
import 'support/checkout_intention_reader_cases.dart' show EnumerationReadOnlyStore;
import 'support/checkout_sale_preparation_cases.dart' show checkoutDraft;
import 'android_checkout_cart_test.dart' show TestAndroidOrigin;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const parts = [SalePaymentAllocation('Dinheiro', 5000), SalePaymentAllocation('Cartão de crédito', 5000)];
  const scope = {'projectId':'store-connect-app','uid':'synthetic-owner','storeId':'synthetic-store'};
  Map<String,dynamic> command({List<SalePaymentAllocation>? payments = parts, String method = 'Misto'}) =>
    offlineSaleCommand(id:'split-sale',scope:scope,products:[{'productId':'p','price':100,'quantity':1}],
      totalAmount:100,paymentMethod:method,createdAt:DateTime.utc(2026),payments:payments);

  test('decimal entry is exact and rejects fractions of cents, signs, grouping and exponents', () {
    expect(parsePaymentCents('50,00'),5000);expect(parsePaymentCents('0.29'),29);
    expect(parsePaymentCents('10'),1000);expect(parsePaymentCents(' 0,1 '),10);
    for(final input in ['1,001','1.000,00','1e2','NaN','-1','1,','', '9007199254740992']) {
      expect(parsePaymentCents(input),isNull,reason:input);
    }
  });
  test('two and four immediate parts close exact total; canonical order is deterministic', () {
    expect(validateSplitPayments(parts.reversed.toList(),10000).map((p)=>p.method),['Dinheiro','Cartão de crédito']);
    expect(validateSplitPayments([for(final method in instantPaymentMethods)SalePaymentAllocation(method,25)],100),hasLength(4));
    expect(describeSplitPayments(parts),contains('50,00'));
  });
  test('partial, excessive, zero, unsupported and duplicate payments cannot confirm a sale', () {
    for(final invalid in <List<SalePaymentAllocation>>[
      [parts.first], [parts.first,const SalePaymentAllocation('PIX',4999)],
      [parts.first,const SalePaymentAllocation('PIX',5001)],
      [const SalePaymentAllocation('Dinheiro',0),const SalePaymentAllocation('PIX',10000)],
      [parts.first,const SalePaymentAllocation('Fiado',5000)],
      [parts.first,const SalePaymentAllocation('Dinheiro',5000)],
    ]) {expect(()=>validateSplitPayments(invalid,10000),throwsFormatException);}
  });
  test('single-method historical command has no new field; split values are bound to integrity', () {
    final old=command(payments:null,method:'Dinheiro');expect(old.containsKey('payments'),false);
    final mixed=command();expect(mixed['payments'],parts.map((p)=>p.toJson()).toList());
    final v2={...mixed,'schemaVersion':2,'origin':'online','saleKind':'instant'}..remove('createdAtMs');
    final first=SaleMutationCommand.fromJson(v2);
    final other=SaleMutationCommand.fromJson({...v2,'payments':[
      const SalePaymentAllocation('Dinheiro',4000).toJson(),const SalePaymentAllocation('Cartão de crédito',6000).toJson()]});
    expect(first.integrityHash,isNot(other.integrityHash));
    expect(()=>command(payments:null),throwsFormatException);
    expect(()=>command(method:'Dinheiro'),throwsFormatException);
  });
  for(final size in [const Size(360,640),const Size(320,480)]) {
    testWidgets('dialog requires full distribution and returns both methods at $size', (tester) async {
      tester.view.physicalSize=size;tester.view.devicePixelRatio=1;
      addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
      List<SalePaymentAllocation>? result;
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
        onPressed:()async{result=await showDialog<List<SalePaymentAllocation>>(context:context,
          builder:(_)=>const SplitPaymentDialog(totalCents:10000));},child:const Text('Open'))))));
      await tester.tap(find.text('Open'));await tester.pumpAndSettle();
      FilledButton confirm()=>tester.widget<FilledButton>(find.widgetWithText(FilledButton,'Confirmar pagamento'));
      expect(confirm().onPressed,isNull);
      await tester.enterText(find.byKey(const ValueKey('split-amount-Dinheiro')),'50,00');await tester.pump();
      expect(confirm().onPressed,isNull);
      await tester.enterText(find.byKey(const ValueKey('split-amount-Cartão de crédito')),'60,00');await tester.pump();
      expect(confirm().onPressed,isNull);expect(find.textContaining('Valor excedente'),findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('split-amount-Cartão de crédito')),'50,00');await tester.pump();
      expect(confirm().onPressed,isNotNull);expect(tester.takeException(),isNull);
      await tester.tap(find.text('Confirmar pagamento'));await tester.pumpAndSettle();
      expect(result!.map((p)=>p.toJson()),parts.map((p)=>p.toJson()));
    });
  }
  test('offline split survives restart and lost response with same frozen payload and one effect', () async {
    final dir=Directory.systemTemp.createTempSync('split-queue-');
    var db=AppDatabase.offlineQueue(NativeDatabase(File('${dir.path}/queue.sqlite')));
    var repo=OfflineSalesRepository(database:db);
    var lost=true,effects=0;final payloads=<String>[];
    Map<String,dynamic>? savedResult;
    OfflineSalesSyncService worker()=>OfflineSalesSyncService(repository:repo,activeScope:()async=>scope,
      call:(endpoint,payload)async{
        expect(['getSplitPaymentSaleResultV1','syncSplitPaymentSaleV1'],contains(endpoint));
        expect(payload['payments'],parts.map((p)=>p.toJson()).toList());payloads.add(jsonEncode(payload));
        if(endpoint=='getSplitPaymentSaleResultV1')return savedResult ?? {'status':'not-recorded','requestId':payload['requestId'],'canAutoResend':true};
        if(effects==0)effects++;
        savedResult={'status':'confirmed','requestId':payload['requestId'],'saleId':payload['saleId'],
          'totalCents':payload['expectedTotalCents'],'replayed':true};
        if(lost)throw TimeoutException('Response lost after commit');
        return savedResult!;
      },refresh:(_)async{},requestFiscal:(_)async=>fail('No real fiscal call'));
    try {
      await repo.validateStockAndSaveSale(localId:'mixed-offline',originScope:scope,storeId:'synthetic-store',
        products:[{'productId':'p','name':'Synthetic','price':100,'quantity':1}],totalAmount:100,
        paymentMethod:'Misto',payments:parts,knownStockByProduct:{'p':5});
      final original=await repo.readCommand('mixed-offline');
      expect((await worker().syncPendingSales()).syncedCount,0);
      await db.close();db=AppDatabase.offlineQueue(NativeDatabase(File('${dir.path}/queue.sqlite')));
      repo=OfflineSalesRepository(database:db);lost=false;
      expect((await worker().syncPendingSales()).syncedCount,1);expect(effects,1);
      expect(payloads.toSet(),hasLength(1));expect(await repo.readCommand('mixed-offline'),original);
      expect((await repo.getSale('mixed-offline'))!.status,'synced');
    }finally{await db.close();dir.deleteSync(recursive:true);}
  });
  test('variant split freezes amounts in schema 4, survives restart and preserves deferred boundary', () async {
    final dir = Directory.systemTemp.createTempSync('split-variant-');
    final file = '${dir.path}/sale.sqlite';
    var access = VariantSaleAccess(store: SqliteSaleMutationStore(file), scope: variant_fixture.scope,
      currentScope: () async => variant_fixture.scope, call: (_, data) async => {'status':'not-recorded','saleId':data['saleId']});
    try {
      await expectLater(access.prepare([VariantSaleLine(variant_fixture.choice('a',price:10000),1)], 'A prazo', '',
        customerId:'c',deferred:{'installmentCount':1,'firstDueDate':'2026-11-15','utcOffsetMinutes':-180},payments:parts),throwsStateError);
      await access.prepare([VariantSaleLine(variant_fixture.choice('a',price:10000),1)],'Misto','',payments:parts);
      final command=(await access.pending())!['command'];expect(command['payments'],parts.map((p)=>p.toJson()).toList());
      await access.close();
      access=VariantSaleAccess(store:SqliteSaleMutationStore(file),scope:variant_fixture.scope,
        currentScope:()async=>variant_fixture.scope,call:(_,data)async=>{'status':'not-recorded','saleId':data['saleId']});
      expect((await access.pending())!['command'],command);
      await access.consultOriginal();expect((await access.pending())!['command'],command);
    } finally {await access.close();dir.deleteSync(recursive:true);}
  });
  test('read-only intention reader recognizes split without mutating the original command', () async {
    final dir=Directory.systemTemp.createTempSync('split-reader-');
    final storage=SqliteSaleMutationStore('${dir.path}/sale.sqlite');
    final context=CoordinatorContextFake(),generation=CheckoutIntentionGeneration();
    final readonly=EnumerationReadOnlyStore(storage);
    try {
      final preparation=CheckoutSalePreparation(store:storage,session:CheckoutSaleSession(context.binding!.context));
      final draft=checkoutDraft();draft['paymentMethod']='Misto';
      final total=draft['expectedTotalCents'] as int;
      draft['payments']=[{'method':'Dinheiro','amountCents':1},{'method':'PIX','amountCents':total-1}];
      await preparation.persistAssociated(preparation.newAssociatedPurchase(draft));
      final reader=CheckoutIntentionReader(store:readonly,context:context,generation:generation);
      final scan=await reader.scan();expect(scan.status,CheckoutIntentionScanStatus.complete);
      expect(scan.entries.single.canSelectV2,true);await reader.selectV2(scan,scan.entries.single);
      expect(readonly.writes,0);
    }finally{await storage.close();dir.deleteSync(recursive:true);}
  });
  test('associated V2 checkout retains split amounts through its existing immutable ledger', () async {
    SharedPreferences.setMockInitialValues({});
    final dir=Directory.systemTemp.createTempSync('split-v2-');
    final storage=SqliteSaleMutationStore('${dir.path}/attempts.sqlite');final origin=TestAndroidOrigin();
    final checkout=AndroidCheckoutCart(origin:origin,store:storage);
    final cart=CartProvider()..addItem(Product(id:'p',name:'Synthetic',price:100,quantidade:5,minimumStock:0));
    try {
      final sale=await checkout.submit(cart,'s','Misto','',payments:parts);
      expect(origin.commands.single['payments'],parts.map((p)=>p.toJson()).toList());
      expect(await checkout.applyConfirmed(sale),true);expect(cart.itemCount,0);
      expect(await checkout.applyConfirmed(sale),false);expect(origin.sends,1);
    }finally{checkout.close();origin.dispose();await storage.close();dir.deleteSync(recursive:true);}
  });
  for (final cartChanges in [false, true]) {
    testWidgets('actual payment sheet submits two parts once or refuses a changed cart: $cartChanges', (tester) async {
      SharedPreferences.setMockInitialValues({'fiado_enabled':false});
      final dir=Directory.systemTemp.createTempSync('split-sheet-');
      final storage=SqliteSaleMutationStore('${dir.path}/attempts.sqlite');final origin=TestAndroidOrigin();
      final checkout=AndroidCheckoutCart(origin:origin,store:storage);
      final product=Product(id:'p',name:'Synthetic',price:100,quantidade:5,minimumStock:0);
      final cart=CartProvider()..addItem(product);
      try {
        await tester.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(
          home:Scaffold(body:Builder(builder:(context)=>TextButton(onPressed:()=>showModalBottomSheet<void>(
            context:context,builder:(_)=>PaymentOptionsSheet(storeId:'s',notes:'',localV2Checkout:checkout)),
            child:const Text('Open checkout')))))));
        await tester.tap(find.text('Open checkout'));await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Dividir pagamento'));
        await tester.tap(find.text('Dividir pagamento'));await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const ValueKey('split-amount-Dinheiro')),'50');
        await tester.enterText(find.byKey(const ValueKey('split-amount-Cartão de crédito')),'50');
        if (cartChanges) cart.addItem(product);
        await tester.pump();await tester.tap(find.text('Confirmar pagamento'));await tester.pumpAndSettle();
        expect(origin.sends,cartChanges?0:1);
        expect(cart.itemCount,cartChanges?1:0);
        if (!cartChanges) expect(origin.commands.single['payments'],parts.map((p)=>p.toJson()).toList());
        if (cartChanges) expect(find.textContaining('O carrinho ou a conta mudou'),findsOneWidget);
        expect(tester.takeException(),isNull);
      }finally{checkout.close();origin.dispose();await storage.close();dir.deleteSync(recursive:true);}
    });
  }
  for (final hasQr in [false, true]) {
    testWidgets('PIX part keeps its amount and exposes the existing store QR only when available: $hasQr', (tester) async {
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:SplitPaymentDialog(totalCents:10000,
        pixQrCodeUrl:hasQr?'https://example.invalid/synthetic-qr.png':null))));
      await tester.enterText(find.byKey(const ValueKey('split-amount-Dinheiro')),'50');
      await tester.enterText(find.byKey(const ValueKey('split-amount-Cartão de crédito')),'50');
      await tester.tap(find.text('Cartão de crédito'));await tester.pumpAndSettle();
      await tester.tap(find.text('PIX').last);await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byKey(const ValueKey('split-amount-PIX'))).controller!.text,'50');
      expect(find.text('Ver QR Code PIX da loja'),hasQr?findsOneWidget:findsNothing);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton,'Confirmar pagamento')).onPressed,isNotNull);
      expect(tester.takeException(),isNull);
    });
  }
}
