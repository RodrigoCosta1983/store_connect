// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/firebase/firebase_options_hml.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/models/product_model.dart';
import 'package:store_connect/screens/sales/new_sale_screen.dart';
import 'package:store_connect/data/local/offline_sales_repository.dart';

class _Auth extends FirebaseAuthPlatform {
  @override FirebaseAuthPlatform delegateFor({required FirebaseApp app})=>this;
  @override FirebaseAuthPlatform setInitialValues({dynamic currentUser,String? languageCode})=>this;
  @override UserPlatform? get currentUser=>null;
  @override Stream<UserPlatform?> authStateChanges()=>Stream.value(null);
}
class _Offline extends Fake implements OfflineSalesRepository {
  @override Stream<int> watchWaitingSalesCount()=>Stream.value(0).asBroadcastStream();
}
class _Firestore extends FirebaseFirestorePlatform {
  _Firestore():super(appInstance:Firebase.app(),databaseChoice:'(default)');
  final paths=<String>[];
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
  @override Future<DocumentSnapshotPlatform> get([GetOptions options=const GetOptions()]) async=>fake.snapshot(path,{});
  @override Stream<DocumentSnapshotPlatform> snapshots({bool includeMetadataChanges=false,required ListenSource listenSource})=>Stream.value(fake.snapshot(path,{}));
}
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(()async{
    setupFirebaseCoreMocks();await Firebase.initializeApp();
    AppConfiguration.configure(AppEnvironment.hml);
    FirebaseAuthPlatform.instance=_Auth();FirebaseFirestorePlatform.instance=_Firestore();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/package_info'),(_)async=>{'appName':'Fixture','packageName':'fixture','version':'1','buildNumber':'1'});
  });
  testWidgets('actual Nova Venda: typing simple COD displays corresponding product', (tester)async{
    tester.view.physicalSize=const Size(1365,900);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final cart=CartProvider()..addItem(Product(id:'fixture-cart',name:'Carrinho',price:10,quantidade:5,minimumStock:0));
    await tester.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:NewSaleScreen(storeId:'fixture',offlineRepository:_Offline(),connectivityCheck:()async=>false,connectivityEvents:const Stream.empty()))));
    await tester.pump();await tester.pump(const Duration(milliseconds:300));
    expect(find.text('Café'),findsOneWidget);
    await tester.tap(find.byIcon(Icons.search));await tester.pump();
    await tester.enterText(find.byType(TextField),'000123');await tester.pump();await tester.pump(const Duration(milliseconds:300));
    expect(find.textContaining('Café'),findsOneWidget);expect(find.textContaining('Chá'),findsNothing);
    expect(find.textContaining('000123'),findsWidgets); await tester.tap(find.byIcon(Icons.close)); await tester.pumpAndSettle(); expect(find.byIcon(Icons.search),findsOneWidget); expect(find.byIcon(Icons.shopping_cart),findsOneWidget); expect(cart.itemCount,1); expect(cart.items['fixture-cart']!.quantity,1);
    await tester.pumpWidget(const SizedBox.shrink());cart.dispose();
  });
}
