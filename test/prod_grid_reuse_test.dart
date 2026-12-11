// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:store_connect/widgets/post_sale_receipt_prompt.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/firebase/app_environment.dart';

import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/screens/sales/new_sale_screen.dart';
import 'package:store_connect/data/local/offline_sales_repository.dart';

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
class _Offline extends Fake implements OfflineSalesRepository {
  @override Stream<int> watchWaitingSalesCount()=>Stream.value(0);
}
class _Firestore extends FirebaseFirestorePlatform {
  _Firestore():super(appInstance:Firebase.app(),databaseChoice:'(default)');
  final changes=StreamController<void>.broadcast();
  bool changed=false;
  final paths=<String>[];
  final storePaths=<String>[];
  DocumentSnapshotPlatform snapshot(String p,Map<String,dynamic> d)=>DocumentSnapshotPlatform(this,p,d,InternalSnapshotMetadata(hasPendingWrites:false,isFromCache:false));
  QuerySnapshotPlatform rows(String p)=>QuerySnapshotPlatform(
    p.endsWith('/products')?[
      snapshot('$p/coffee',{'name':changed?'Z Café':'Café','name_lowercase':changed?'z café':'café','cod':'000123','price':10,'quantidade':changed?2:5}),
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
  @override Stream<QuerySnapshotPlatform> snapshots({bool includeMetadataChanges=false,required ListenSource listenSource}) {fake.paths.add(path);return Stream<QuerySnapshotPlatform>.multi((controller){controller.add(fake.rows(path));final subscription=fake.changes.stream.listen((_){controller.add(fake.rows(path));});controller.onCancel=subscription.cancel;});}
}
class _Document extends DocumentReferencePlatform {
  final _Firestore fake;
  _Document(this.fake,String p):super(fake,p);
  @override Future<DocumentSnapshotPlatform> get([GetOptions options=const GetOptions()]) async=>fake.snapshot(path,{});
  @override Stream<DocumentSnapshotPlatform> snapshots({bool includeMetadataChanges=false,required ListenSource listenSource}){fake.storePaths.add(path);return Stream.value(fake.snapshot(path,{}));}
}

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 late _Firestore db;
 setUpAll(()async{TestFirebaseCoreHostApi.setUp(_HmlCore());await Firebase.initializeApp();AppConfiguration.configure(AppEnvironment.production);FirebaseAuthPlatform.instance=_Auth();db=_Firestore();FirebaseFirestorePlatform.instance=db;
 TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/package_info'),(_)async=>{'appName':'Fixture','packageName':'MKbZSI6ncHYZAEmFvCv9','version':'1','buildNumber':'1'});});
 testWidgets('catalog reorder retains exact product element and applies fresh quantity', (t)async {
  t.view.physicalSize=const Size(1365,900);t.view.devicePixelRatio=1;addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  final cart=CartProvider();
  await t.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:NewSaleScreen(storeId:'MKbZSI6ncHYZAEmFvCv9',offlineRepository:_Offline(),connectivityCheck:()async=>false,connectivityEvents:const Stream.empty()))));
  await t.pump();await t.pump(const Duration(milliseconds:300));
  final key=find.byKey(const ValueKey('MKbZSI6ncHYZAEmFvCv9/coffee'));expect(key,findsOneWidget);
  final element=t.element(key);expect(find.textContaining('Estoque: 5'),findsOneWidget);
  db.changed=true;db.changes.add(null);await t.pump();await t.pump(const Duration(milliseconds:50));
  expect(identical(t.element(key),element),true);expect(find.text('Z Café'),findsOneWidget);
  expect(find.textContaining('Estoque: 2'),findsOneWidget);expect(cart.itemCount,0);
  expect(db.paths.where((p)=>p=='stores/MKbZSI6ncHYZAEmFvCv9/products').length,1);
  await t.pumpWidget(const SizedBox.shrink());cart.dispose();
 });
 tearDownAll(()async{await db.changes.close();});
 testWidgets('Nova Venda stays alive and receives stock while receipt dialog is open', (t)async {
  db.changed=false;db.paths.clear();db.storePaths.clear();
  t.view.physicalSize=const Size(1365,900);t.view.devicePixelRatio=1;addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  final cart=CartProvider();
  await t.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:NewSaleScreen(storeId:'MKbZSI6ncHYZAEmFvCv9',offlineRepository:_Offline(),connectivityCheck:()async=>false,connectivityEvents:const Stream.empty()))));
  await t.pump();await t.pump(const Duration(milliseconds:300));
  final state=t.state(find.byType(NewSaleScreen));
  final product=t.element(find.byKey(const ValueKey('MKbZSI6ncHYZAEmFvCv9/coffee')));
  var reads=0;
  final prompt=PostSaleReceiptPrompt(loadSavedSale:(store,id)async{reads++;throw StateError('Decline must not read');});
  final dialog=prompt.offer(t.element(find.byType(NewSaleScreen)),storeId:'MKbZSI6ncHYZAEmFvCv9',saleId:'synthetic-confirmed',serverConfirmed:true);
  await t.pumpAndSettle();db.changed=true;db.changes.add(null);await t.pump();
  expect(find.text('Deseja imprimir o cupom?'),findsOneWidget);
  expect(identical(t.state(find.byType(NewSaleScreen)),state),true);
  await t.tap(find.text('Não, finalizar'));await t.pumpAndSettle();await dialog;
  expect(identical(t.element(find.byKey(const ValueKey('MKbZSI6ncHYZAEmFvCv9/coffee'))),product),true);
  expect(find.textContaining('Estoque: 2'),findsOneWidget);
  expect(db.paths.where((p)=>p=='stores/MKbZSI6ncHYZAEmFvCv9/products').length,1);expect(reads,0);expect(cart.itemCount,0);
  await t.pumpWidget(const SizedBox.shrink());cart.dispose();
 });
}
