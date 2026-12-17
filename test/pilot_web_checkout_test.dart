// Synthetic SDK/UI boundary. No callable, Auth mutation or remote Firestore.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'fixtures/sales_characterization_fixtures.dart';
import 'support/sales_characterization_firestore.dart';
import 'pilot_web_transport_test.dart' show Harness;

class DemoCore extends MockFirebaseApp {
 @override Future<List<CoreInitializeResponse>> initializeCore() async=>[
  CoreInitializeResponse(name:'[DEFAULT]',options:CoreFirebaseOptions(apiKey:'synthetic',
   appId:'1:123:web:synthetic',messagingSenderId:'123',projectId:'demo-pilot-web'),pluginConstants:{})];
}
class SyntheticAuth extends FirebaseAuthPlatform {
 @override FirebaseAuthPlatform delegateFor({required FirebaseApp app})=>this;
 @override FirebaseAuthPlatform setInitialValues({dynamic currentUser,String? languageCode})=>this;
 @override UserPlatform? get currentUser=>null;
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 late SalesCharacterizationFirestore db;late CartProvider cart;late Harness h;
 var writes=0;Map<String,dynamic>? receipt;var loseResponse=false;
 setUpAll(()async{
  TestFirebaseCoreHostApi.setUp(DemoCore());await Firebase.initializeApp();
  FirebaseAuthPlatform.instance=SyntheticAuth();
  FieldValueFactoryPlatform.instance=SalesFieldValues();db=SalesCharacterizationFirestore();FirebaseFirestorePlatform.instance=db;
 });
 setUp((){
  SharedPreferences.setMockInitialValues({});db.docs.clear();db.commits.clear();db.reads.clear();db.ids=0;
  db.failAfterCommit=false;db.failCash=false;db.failAfterBatchCommit=false;
  db.docs[characterizationStore]={'subscriptionStatus':'active','subscriptionType':'pro'};
  db.docs['$characterizationStore/products/p']={...manualStock(),'price':10.0};
  db.docs['stores/synthetic-store']={'subscriptionStatus':'active','subscriptionType':'pro'};
  db.docs['stores/synthetic-store/products/p']={...manualStock(),'price':10.0};
  cart=CartProvider()..addItem(characterizationProduct(price:10));h=Harness();writes=0;receipt=null;loseResponse=false;
  h.effect=(endpoint,envelope)async {
   final command=envelope['command'];
   if(endpoint=='getPilotInstantResultV1')return receipt??{'status':'not-recorded','saleId':command['saleId'],'definitive':false};
   writes++;receipt={'status':'confirmed','saleId':command['saleId'],'totalCents':command['expectedTotalCents'],'replayed':false};
   if(loseResponse)throw TimeoutException('synthetic committed response lost');
   return receipt!;
  };
 });
 tearDown(()=>cart.dispose());
 Future<void> open(WidgetTester tester)async{
  tester.view.physicalSize=const Size(1200,2000);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:Scaffold(body:Builder(
   builder:(context)=>TextButton(onPressed:()=>showDialog<bool>(context:context,
    builder:(_)=>Material(child:PaymentOptionsSheet(storeId:'synthetic-store',notes:'',
      protectedCheckoutFactory:(_)async=>h.open()))),child:const Text('Open')))))));
  await tester.tap(find.text('Open'));await tester.pumpAndSettle();
 }
 testWidgets('protected sale confirms once, clears only its cart and reuses Phase 3 finish prompt',(tester)async{
  await open(tester);await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();
  expect(writes,1);expect(db.commits,isEmpty);expect(cart.items,isEmpty);
  expect(find.text('Imprimir cupom'),findsOneWidget);expect(find.text('Não, finalizar'),findsOneWidget);
  expect(find.byType(CircularProgressIndicator),findsNothing);
  await tester.tap(find.text('Não, finalizar'));await tester.pumpAndSettle();
  expect(find.text('Escolha a forma de pagamento'),findsNothing);expect(writes,1);
  expect(await h.open().writer.pending(),isNull);
 });
 testWidgets('uncertain sale keeps cart and original ID; another click consults without another confirmation',(tester)async{
  loseResponse=true;await open(tester);await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();
  expect(writes,1);expect(cart.items,isNotEmpty);expect(find.text('Imprimir cupom'),findsNothing);
  final original=(await h.open().writer.pending())!['envelope'];
  await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();
  expect(writes,1);expect(cart.items,isEmpty);expect(db.commits,isEmpty);
  expect(h.calls.last['name'],'getPilotInstantResultV1');expect(h.calls.last['payload'],original);
  expect(find.text('Imprimir cupom'),findsOneWidget);
  await tester.tap(find.text('Não, finalizar'));await tester.pumpAndSettle();expect(writes,1);
 });
 testWidgets('paused or disabled writer never reaches a legacy transaction or clears cart',(tester)async{
  h.policy={...h.policy,'state':'paused','newEffectsAllowed':false};
  await open(tester);await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();
  expect(writes,0);expect(h.calls,isEmpty);expect(db.commits,isEmpty);expect(cart.items,isNotEmpty);
  expect(find.text('Imprimir cupom'),findsNothing);
 });
 testWidgets('ordinary legacy checkout still commits one sale and stock decrement before the receipt',(tester)async{
  h.root={};await open(tester);
  // Existing legacy path inspects IndexedDB; keep its completion in runAsync.
  final confirmed=Completer<void>();
  void changed(){if(cart.items.isEmpty&&!confirmed.isCompleted)confirmed.complete();}
  cart.addListener(changed);addTearDown(()=>cart.removeListener(changed));
  await tester.runAsync(()async{
    await tester.tap(find.text('Dinheiro'));
    await confirmed.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => throw TimeoutException(
        'Legacy checkout: cart confirmation not observed'),
    );
  });
  await tester.pumpAndSettle();
  expect(writes,0);expect(h.calls,isEmpty);expect(cart.items,isEmpty);
  expect(db.rows('stores/synthetic-store/sales'),hasLength(1));expect(db.commits,hasLength(1));
  expect(db.docs['stores/synthetic-store/products/p']!['quantidade'],19);
  expect(find.text('Imprimir cupom'),findsOneWidget);
  await tester.tap(find.text('Não, finalizar'));await tester.pumpAndSettle();
  expect(db.commits,hasLength(1));expect(find.text('Escolha a forma de pagamento'),findsNothing);
 }, timeout: const Timeout(Duration(seconds: 45)));
 testWidgets('read-only original-result action preserves a changed current cart and never resends',(tester)async{
  loseResponse=true;await open(tester);await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();
  final revision=cart.revision;
  await tester.tap(find.text('Consultar venda protegida (sem reenviar)'));
  // A loading animation remains behind this modal. Await its frames, not global quiescence.
  await tester.pump();await tester.pump(const Duration(milliseconds:300));
  expect(find.text('Resultado da venda protegida'),findsOneWidget);expect(writes,1);
  expect(identical(cart.revision,revision),true);expect(cart.items,isNotEmpty);
  await tester.tap(find.text('Manter referencia'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds:300));
  expect(find.text('Resultado da venda protegida'),findsNothing);
  expect((await h.open().writer.pending())!['status'],'confirmed');expect(writes,1);
  expect(db.commits,isEmpty);
 }, timeout: const Timeout(Duration(seconds: 45)));
}
