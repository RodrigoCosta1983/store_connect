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



class _HmlCore extends MockFirebaseApp {
  @override Future<List<CoreInitializeResponse>> initializeCore()async=>[
    CoreInitializeResponse(name:'[DEFAULT]',options:CoreFirebaseOptions(
      apiKey:'synthetic-hml',projectId:'store-connect-app',appId:'1:294766590074:android:f993b08bb3f300b2afe3c3',messagingSenderId:'synthetic'),pluginConstants:{})];
}
class _Auth extends FirebaseAuthPlatform {
  @override FirebaseAuthPlatform delegateFor({required FirebaseApp app})=>this;
  @override FirebaseAuthPlatform setInitialValues({dynamic currentUser,String? languageCode})=>this;
  @override UserPlatform? get currentUser=>null;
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
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();late _Firestore db;
 setUpAll(()async{TestFirebaseCoreHostApi.setUp(_HmlCore());await Firebase.initializeApp();AppConfiguration.configure(AppEnvironment.production);FirebaseAuthPlatform.instance=_Auth();db=_Firestore();FirebaseFirestorePlatform.instance=db;SharedPreferences.setMockInitialValues({});});
 testWidgets('366 reais split survives harmless sheet rebuild and forwards exact allocations once', (t)async {
  final cart=CartProvider(),access=_Access();bool? returned;late StateSetter rebuildSheet;
  cart.addVariant(VariantSaleChoice(scope:access.scope,productId:'shirt',variantId:'blue-p',name:'Blue P',unitPriceCents:36600,availableQuantity:5,epoch:1));
  await t.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:Builder(builder:(home)=>Scaffold(body:TextButton(child:const Text('Nova Venda'),onPressed:()async{
    returned=await showModalBottomSheet<bool>(context:home,isScrollControlled:true,builder:(_)=>StatefulBuilder(builder:(c,set){rebuildSheet=set;return PaymentOptionsSheet(storeId:'MKbZSI6ncHYZAEmFvCv9',notes:'',variantSaleFactory:(_)async=>access);}));
  }))))));
  await t.tap(find.text('Nova Venda'));await t.pumpAndSettle();await t.tap(find.text('Dividir pagamento'));await t.pumpAndSettle();
  await t.enterText(find.byKey(const ValueKey('split-amount-Dinheiro')),'100,00');
  await t.enterText(find.byKey(const ValueKey('split-amount-Cartão de crédito')),'266,00');await t.pump();
  expect(find.text('Falta distribuir: '+paymentMoney(0)),findsOneWidget);
  rebuildSheet((){});await t.pump();
  await t.ensureVisible(find.text('Confirmar pagamento'));await t.tap(find.text('Confirmar pagamento'));await t.pump();await t.pump(const Duration(milliseconds:300));
  expect(access.prepared,1);
  expect(access.receivedMethod,'Misto');
  expect(access.receivedPayments!.map((p)=>p.toJson()).toList(),[{'method':'Dinheiro','amountCents':10000},{'method':'Cartão de crédito','amountCents':26600}]);
  expect(find.byType(CircularProgressIndicator),findsOneWidget);expect(find.text('Deseja imprimir o cupom?'),findsNothing);
  access.gate.complete({'status':'confirmed','saleId':'synthetic-sale'});await t.pump();await t.pump();
  expect(access.acknowledged,1);expect(find.text('Deseja imprimir o cupom?'),findsNothing);
  access.ack.complete();await t.pumpAndSettle();
  expect(find.text('Deseja imprimir o cupom?'),findsOneWidget);expect(find.byType(CircularProgressIndicator),findsNothing);expect(find.byType(SnackBar),findsNothing);
  expect(find.text('Venda concluída. Finalizando cupom…'),findsNothing);
  expect(find.text('Venda confirmada. Finalizando opção de cupom…'),findsNothing);
  expect(find.text('Finalizar'),findsNothing);
  expect(db.gets.where((p)=>p=='stores/MKbZSI6ncHYZAEmFvCv9/sales/synthetic-sale').length,1);expect(cart.itemCount,0);
  await t.tap(find.text('Não, finalizar'));await t.pumpAndSettle();expect(returned,true);expect(find.text('Nova Venda'),findsOneWidget);expect(access.prepared,1);
  await t.pumpWidget(const SizedBox.shrink());cart.dispose();
 });
}
