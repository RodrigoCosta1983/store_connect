import 'package:store_connect/services/android_checkout_cart.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:store_connect/services/checkout_coordinator_ports.dart';
import 'package:store_connect/services/checkout_sale_preparation.dart';
import 'package:store_connect/services/sale_mutation_ledger.dart';
import 'package:store_connect/models/product_model.dart';
import 'package:store_connect/widgets/split_payment_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'package:store_connect/services/variant_sale.dart';

import 'package:store_connect/models/sale_payment_allocation.dart';
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/firebase/app_environment.dart';

import 'package:store_connect/providers/cart_provider.dart';



String? _uid;
class _User extends Fake with MockPlatformInterfaceMixin implements UserPlatform {
 final String value;_User(this.value);
 @override String get uid=>value;
}
class _HmlCore extends MockFirebaseApp {
  @override Future<List<CoreInitializeResponse>> initializeCore()async=>[
    CoreInitializeResponse(name:'[DEFAULT]',options:CoreFirebaseOptions(
      apiKey:'synthetic-hml',projectId:'store-connect-app',appId:'1:294766590074:android:f993b08bb3f300b2afe3c3',messagingSenderId:'synthetic'),pluginConstants:{})];
}
class _Auth extends FirebaseAuthPlatform {
  @override FirebaseAuthPlatform delegateFor({required FirebaseApp app})=>this;
  @override FirebaseAuthPlatform setInitialValues({dynamic currentUser,String? languageCode})=>this;
  @override UserPlatform? get currentUser=>_uid==null?null:_User(_uid!);
  @override Stream<UserPlatform?> authStateChanges()=>Stream.value(null);
}

class _Firestore extends FirebaseFirestorePlatform {
  _Firestore():super(appInstance:Firebase.app(),databaseChoice:'(default)');
  final paths=<String>[];
  final storePaths=<String>[];
  final gets=<String>[];
  DocumentSnapshotPlatform snapshot(String p,Map<String,dynamic> d)=>DocumentSnapshotPlatform(this,p,d,InternalSnapshotMetadata(hasPendingWrites:false,isFromCache:false));
  QuerySnapshotPlatform rows(String p)=>QuerySnapshotPlatform(
    p.endsWith('/products')?[
      snapshot('$p/coffee',{'name':'Café','name_lowercase':'café','cod':'000123','price':10,'quantidade':5}),
      snapshot('$p/tea',{'name':'Chá','cod':'OUTRO','price':5,'quantidade':3}),
    ]:[],[],SnapshotMetadataPlatform(false,false));
  @override FirebaseFirestorePlatform delegateFor({required FirebaseApp app,required String databaseId})=>this;
  @override CollectionReferencePlatform collection(String p)=>_Collection(this,p);
  @override DocumentReferencePlatform doc(String p)=>_Document(this,p);
}
class _Collection extends CollectionReferencePlatform {
  final _Firestore fake;
  _Collection(this.fake,String p):super(fake,p);
  @override Map<String,dynamic> get parameters=>{'orderBy':<List<dynamic>>[],'where':<List<dynamic>>[]};
  @override DocumentReferencePlatform doc([String? p])=>_Document(fake,'$path/${p??'id'}');
  @override QueryPlatform orderBy(Iterable<List<dynamic>> orders)=>this;
  @override QueryPlatform where(List<List<dynamic>> conditions)=>this;
  @override Stream<QuerySnapshotPlatform> snapshots({bool includeMetadataChanges=false,required ListenSource listenSource}) {fake.paths.add(path);return Stream.value(fake.rows(path));}
}
class _Document extends DocumentReferencePlatform {
  final _Firestore fake;
  _Document(this.fake,String p):super(fake,p);
  @override Future<DocumentSnapshotPlatform> get([GetOptions options=const GetOptions()]) async{fake.gets.add(path);return fake.snapshot(path,{'storeId':'MKbZSI6ncHYZAEmFvCv9','totalAmount':10,'isPaid':true,'products':[]});}
  @override Stream<DocumentSnapshotPlatform> snapshots({bool includeMetadataChanges=false,required ListenSource listenSource}){fake.storePaths.add(path);return Stream.value(fake.snapshot(path,{}));}
}

class _Access extends Fake implements VariantSaleAccess {
 final gate=Completer<Map<String,dynamic>>(),ack=Completer<void>();int prepared=0,acknowledged=0;
 List<SalePaymentAllocation>? receivedPayments;String? receivedMethod;
 @override Map<String,dynamic> get scope=>{'projectId':'store-connect-app','uid':'synthetic','storeId':'MKbZSI6ncHYZAEmFvCv9'};
 @override Future<Map<String,dynamic>> Function() get currentScope=>()async=>scope;
 @override Future<Map<String,dynamic>?> pending()async=>null;
 @override Future<void> prepare(List<VariantSaleLine> lines,String payment,String notes,{List simpleItems=const [],String? customerId,Map<String,dynamic>? deferred,bool offline=false,List<SalePaymentAllocation>? payments})async{prepared++;receivedPayments=payments;receivedMethod=payment;}
 @override Future<Map<String,dynamic>> recover({bool allowSend=false})=>gate.future;
 @override Future<void> acknowledge()async{acknowledged++;await ack.future;}
 @override Future<void> close()async{}
}

class _Binding extends Fake implements CheckoutContextBinding {}
class _Origin extends Fake implements AndroidCheckoutOrigin {
 final binding=_Binding();
 @override CheckoutContextBinding? capture()=>binding;
 @override bool isCurrent(CheckoutContextBinding other)=>identical(binding,other);
}
class _Attempt extends Fake implements SaleMutationAttempt {
 @override SaleAttemptState get state=>SaleAttemptState.confirmed;
}
class _Handle extends Fake implements CheckoutAssociatedHandle {
 @override SaleMutationAttempt get attempt=>_Attempt();
}
class _NativeSale extends Fake implements AndroidCartSale {
 @override CheckoutAssociatedHandle get handle=>_Handle();
}
class _Native extends Fake implements AndroidCheckoutCart {
 final _Origin actor=_Origin();final result=Completer<AndroidCartSale>();
 int sends=0;String? method;List<SalePaymentAllocation>? allocations;
 CartProvider? cart;Object? revision;
 @override AndroidCheckoutOrigin get origin=>actor;
 @override Future<Map<String,dynamic>> readStore()async=>{};
 @override Future<AndroidCartSale> submit(CartProvider cart,String storeId,String payment,String notes,{List<SalePaymentAllocation>? payments}) {
   sends++;method=payment;allocations=payments;this.cart=cart;revision=cart.revision;return result.future;
 }
 @override Future<bool> applyConfirmed(AndroidCartSale sale)async=>cart!.clearIfCurrent(revision!);
}
class _Harness {
 final CartProvider cart=CartProvider();final _Access access=_Access();
 final _Native? native;late StateSetter update;String store='MKbZSI6ncHYZAEmFvCv9',notes='';bool? returned;
 _Harness({bool simple=false}):native=simple?_Native():null {
   if(simple){cart.addItem(Product(id:'simple',name:'Simple',price:366,quantidade:5,minimumStock:0));}
   else {cart.addVariant(VariantSaleChoice(scope:access.scope,productId:'shirt',variantId:'blue-p',name:'Blue P',unitPriceCents:36600,availableQuantity:5,epoch:1,features:const ['split','mixed']));}
 }
 Future<void> mount(WidgetTester t)async {
   await t.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:Builder(builder:(home)=>Scaffold(body:TextButton(child:const Text('Nova Venda'),onPressed:()async{
     returned=await showModalBottomSheet<bool>(context:home,isScrollControlled:true,builder:(_)=>StatefulBuilder(builder:(c,set){update=set;return PaymentOptionsSheet(storeId:store,notes:notes,localV2Checkout:native,variantSaleFactory:(_)async=>access);}));
   }))))));await t.tap(find.text('Nova Venda'));await t.pumpAndSettle();
 }
 Future<void> fillSplit(WidgetTester t,{String credit='266,00'})async {
   await t.tap(find.text('Dividir pagamento'));await t.pumpAndSettle();
   await t.enterText(find.byKey(const ValueKey('split-amount-Dinheiro')),'100,00');
   await t.enterText(find.byKey(const ValueKey('split-amount-Cartão de crédito')),credit);await t.pump();
 }
 Future<void> confirm(WidgetTester t)async {await t.ensureVisible(find.text('Confirmar pagamento'));await t.tap(find.text('Confirmar pagamento'));await t.pump();await t.pump(const Duration(milliseconds:300));}
 Future<void> dispose(WidgetTester t)async {await t.pumpWidget(const SizedBox.shrink());cart.dispose();}
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 setUpAll(()async{TestFirebaseCoreHostApi.setUp(_HmlCore());await Firebase.initializeApp();AppConfiguration.configure(AppEnvironment.production);FirebaseAuthPlatform.instance=_Auth();FirebaseFirestorePlatform.instance=_Firestore();SharedPreferences.setMockInitialValues({});});
 setUp(()=>_uid=null);
 for(final change in ['cart','store','notes','user']) {
  testWidgets('real '+change+' change refuses split visibly without submission', (t)async {
   final h=_Harness();await h.mount(t);await h.fillSplit(t);
   if(change=='cart'){h.cart.addVariant(h.cart.variantItems.single.choice);}
   if(change=='store'){h.update(()=>h.store='other-store');}
   if(change=='notes'){h.update(()=>h.notes='new notes');}
   if(change=='user'){_uid='different-user';}
   await t.pump();await h.confirm(t);
   expect(h.access.prepared,0);expect(h.access.acknowledged,0);expect(h.returned,isNull);
   expect(find.text('O carrinho ou a conta mudou. Confira a venda antes de pagar.'),findsOneWidget);
   expect(find.text('Deseja imprimir o cupom?'),findsNothing);expect(h.cart.itemCount,1);
   await h.dispose(t);
  });
 }
 testWidgets('unknown split keeps cart and never offers receipt', (t)async {
   final h=_Harness();await h.mount(t);await h.fillSplit(t);await h.confirm(t);
   expect(h.access.prepared,1);h.access.gate.complete({'status':'unknown','saleId':'synthetic-sale'});await t.pumpAndSettle();
   expect(h.cart.itemCount,1);expect(h.access.acknowledged,0);expect(h.returned,isNull);
   expect(find.text('Deseja imprimir o cupom?'),findsNothing);
   expect(find.textContaining('Venda não confirmada'),findsWidgets);
   await h.dispose(t);
 });
 testWidgets('simple native split uses same existing submit with exact 100/266 allocations', (t)async {
   final h=_Harness(simple:true);await h.mount(t);await h.fillSplit(t);h.update((){});await t.pump();await h.confirm(t);
   expect(h.native!.sends,1);expect(h.native!.method,'Misto');
   expect(h.native!.allocations!.map((p)=>p.toJson()).toList(),[{'method':'Dinheiro','amountCents':10000},{'method':'Cartão de crédito','amountCents':26600}]);
   expect(h.cart.totalAmount,366);expect(h.returned,isNull);
   h.native!.result.complete(_NativeSale());await t.pumpAndSettle();expect(h.returned,true);expect(h.cart.itemCount,0);
   await h.dispose(t);
 });
 testWidgets('simple cash remains on same native submit without split allocations', (t)async {
   final h=_Harness(simple:true);await h.mount(t);await t.tap(find.text('Dinheiro'));await t.pump();
   expect(h.native!.sends,1);expect(h.native!.method,'Dinheiro');expect(h.native!.allocations,isNull);
   h.update((){});await t.pump();h.native!.result.complete(_NativeSale());await t.pumpAndSettle();
   expect(h.returned,true);expect(h.cart.itemCount,0);await h.dispose(t);
 });
 testWidgets('incomplete allocation stays disabled; cancel leaves current cart untouched', (t)async {
   final h=_Harness(simple:true);await h.mount(t);await h.fillSplit(t,credit:'265,99');
   expect(t.widget<FilledButton>(find.widgetWithText(FilledButton,'Confirmar pagamento')).onPressed,isNull);
   expect(h.native!.sends,0);await t.tap(find.widgetWithText(TextButton,'Cancelar').last);await t.pumpAndSettle();
   expect(find.byType(SplitPaymentDialog),findsNothing);expect(h.returned,isNull);expect(h.cart.totalAmount,366);
   await h.dispose(t);
 });
 test('cent values and duplicate methods retain existing validation',(){
   expect(validateSplitPayments(const [SalePaymentAllocation('Dinheiro',10000),SalePaymentAllocation('Cartão de crédito',26600)],36600).fold<int>(0,(sum,p)=>sum+p.amountCents),36600);
   expect(()=>validateSplitPayments(const [SalePaymentAllocation('Dinheiro',10000),SalePaymentAllocation('Cartão de crédito',26599)],36600),throwsFormatException);
   expect(()=>validateSplitPayments(const [SalePaymentAllocation('Dinheiro',10000),SalePaymentAllocation('Dinheiro',26600)],36600),throwsFormatException);
 });
}
