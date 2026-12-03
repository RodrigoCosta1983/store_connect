// Synthetic SDK boundary; exercises the actual production payment components.
// ignore_for_file: depend_on_referenced_packages
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/models/customer_model.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'package:store_connect/widgets/confirm_fiado_dialog.dart';
import 'package:store_connect/widgets/split_payment_dialog.dart';
import 'package:store_connect/widgets/post_sale_receipt_prompt.dart';
import 'package:store_connect/widgets/variant_sale_widgets.dart';
import 'fixtures/sales_characterization_fixtures.dart';
import 'pilot_web_checkout_test.dart' show DemoCore, SyntheticAuth;
import 'pilot_web_transport_test.dart' show MemoryIntents,Harness;
import 'support/sales_characterization_firestore.dart';

const scope={'projectId':'demo-pilot-web','storeId':'synthetic-store','uid':'synthetic-owner'};
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 late SalesCharacterizationFirestore db;
 setUpAll(()async{TestFirebaseCoreHostApi.setUp(DemoCore());await Firebase.initializeApp();FirebaseAuthPlatform.instance=SyntheticAuth();db=SalesCharacterizationFirestore();FirebaseFirestorePlatform.instance=db;});
 setUp((){SharedPreferences.setMockInitialValues({'fiado_enabled':true});db.docs.clear();db.commits.clear();db.docs['stores/synthetic-store']={'subscriptionStatus':'active','subscriptionType':'pro'};});
 Future<void> launch(WidgetTester tester,CartProvider cart,PaymentOptionsSheet Function() sheet)async{
  await tester.binding.setSurfaceSize(const Size(1200,1200));
  await tester.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
   onPressed:()=>showModalBottomSheet<bool>(context:context,isScrollControlled:true,builder:(_)=>sheet()),child:const Text('Finalizar venda')))))));
  await tester.tap(find.text('Finalizar venda'));await tester.pumpAndSettle();expect(find.byType(PaymentOptionsSheet),findsOneWidget);expect(find.byType(VariantSalePayment),findsNothing);
 }
 Future<void> finish(WidgetTester tester)async{
  expect(find.byType(PostSaleReceiptDialog),findsOneWidget);await tester.tap(find.text('Não, finalizar'));await tester.pumpAndSettle();expect(find.byType(PaymentOptionsSheet),findsNothing);await tester.pumpWidget(const SizedBox.shrink());await tester.binding.setSurfaceSize(null);
 }
 testWidgets('simple sales still use the existing payment sheet and receipt', (tester)async{
  final cart=CartProvider()..addItem(characterizationProduct(price:10));final h=Harness();h.effect=(name,envelope)async=>name=='pilotInstantV1'?{'status':'confirmed','saleId':envelope['command']['saleId'],'totalCents':1000}:{'status':'not-recorded','saleId':envelope['command']['saleId']};
  await launch(tester,cart,()=>PaymentOptionsSheet(storeId:'synthetic-store',notes:'',protectedCheckoutFactory:(_)async=>h.open()));
  await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();expect(cart.itemCount,0);await finish(tester);cart.dispose();
 });
 for(final method in ['Dinheiro','Misto','A prazo']){
  testWidgets('mixed $method uses the normal payment and confirmation components',(tester)async{
   final cart=CartProvider()..addItem(characterizationProduct(price:5));cart.addVariant(VariantSaleChoice(scope:scope,productId:'shirt',variantId:'blue-small',name:'Camiseta — Cor: Azul · Tamanho: P',unitPriceCents:1000,availableQuantity:5,epoch:3,admissionContract:'f10-independent-online-1',saleSchemaVersion:5,features:const ['mixed','split','deferred']));
   if(method=='A prazo')cart.selectCustomer(Customer(id:'customer',name:'Cliente sintético'));
   final store=MemoryIntents(),calls=<String>[];Map<String,dynamic>? command;
   final access=VariantSaleAccess(store:store,scope:scope,currentScope:()async=>scope,call:(name,data)async{calls.add(name);if(name=='getVariantSaleResultV1')return{'status':'not-recorded','saleId':data['saleId']};expect(name,'confirmVariantSaleV1');command=data;return{'status':'confirmed','saleId':data['saleId'],'totalCents':1500};});
   await launch(tester,cart,()=>PaymentOptionsSheet(storeId:'synthetic-store',notes:'observação única',variantSaleFactory:(_)async=>access));
   expect(find.text('Escolha a forma de pagamento'),findsOneWidget);
   if(method=='Misto'){
    await tester.tap(find.text('Dividir pagamento'));await tester.pumpAndSettle();expect(find.byType(SplitPaymentDialog),findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0),'10,00');await tester.enterText(find.byType(TextField).at(1),'5,00');await tester.pumpAndSettle();await tester.tap(find.text('Confirmar pagamento'));
   }else if(method=='A prazo'){
    await tester.tap(find.text('Crédito / A Prazo'));await tester.pumpAndSettle();expect(find.byType(ConfirmFiadoDialog),findsOneWidget);
    await tester.tap(find.text('Escolher'));await tester.pumpAndSettle();await tester.tap(find.text('OK'));await tester.pumpAndSettle();await tester.tap(find.text('Confirmar Venda'));
   }else await tester.tap(find.text('Dinheiro'));
   await tester.pumpAndSettle();expect(command,isNotNull);expect(command!['schemaVersion'],5);expect(command!['items'].length,2);expect(command!['expectedTotalCents'],1500);expect(command!['paymentMethod'],method);expect(command!['notes'],'observação única');
   if(method=='A prazo'){expect(command!['customerId'],'customer');expect(command!['deferred']['installmentCount'],1);}if(method=='Misto')expect(command!['payments'].length,2);
   expect(calls,['getVariantSaleResultV1','confirmVariantSaleV1']);expect(cart.itemCount,0);expect(db.commits,isEmpty);await finish(tester);cart.dispose();
  });
 }
 testWidgets('unavailable mixed and deferred operations are not offered as usable',(tester)async{
  final cart=CartProvider()..addItem(characterizationProduct(price:5));cart.addVariant(VariantSaleChoice(scope:scope,productId:'shirt',variantId:'old',name:'Antiga',unitPriceCents:1000,availableQuantity:2,epoch:2,admissionContract:'f10-independent-online-1'));
  final store=MemoryIntents();final access=VariantSaleAccess(store:store,scope:scope,currentScope:()async=>scope,call:(_,__)async=>throw StateError('must not send'));
  await launch(tester,cart,()=>PaymentOptionsSheet(storeId:'synthetic-store',notes:'',variantSaleFactory:(_)async=>access));expect(find.text('Crédito / A Prazo'),findsNothing);
  final money=tester.widget<ListTile>(find.ancestor(of:find.text('Dinheiro'),matching:find.byType(ListTile)));expect(money.enabled,false);expect(money.onTap,isNull);expect(store.values,isEmpty);await tester.pumpWidget(const SizedBox.shrink());await tester.binding.setSurfaceSize(null);cart.dispose();
 });
 testWidgets('an uncertain unified sale stays in the same sheet without fallback or resend',(tester)async{
  final cart=CartProvider();cart.addVariant(VariantSaleChoice(scope:scope,productId:'shirt',variantId:'blue',name:'Azul',unitPriceCents:1000,availableQuantity:2,epoch:3,admissionContract:'f10-independent-online-1',saleSchemaVersion:5,features:const ['mixed','split','deferred']));
  final store=MemoryIntents(),calls=<String>[];final access=VariantSaleAccess(store:store,scope:scope,currentScope:()async=>scope,call:(name,data)async{calls.add(name);if(name=='getVariantSaleResultV1')return{'status':'not-recorded','saleId':data['saleId']};throw StateError('uncertain');});
  await launch(tester,cart,()=>PaymentOptionsSheet(storeId:'synthetic-store',notes:'',variantSaleFactory:(_)async=>access));await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();expect(find.byType(PostSaleReceiptDialog),findsNothing);expect(cart.itemCount,1);
  await tester.tap(find.text('Consultar resultado — sem reenviar'));await tester.pumpAndSettle();expect(calls.where((n)=>n=='confirmVariantSaleV1').length,1);expect((await access.pending())!['status'],'unknown');expect(db.commits,isEmpty);await tester.pumpWidget(const SizedBox.shrink());await tester.binding.setSurfaceSize(null);cart.dispose();
 });
}
