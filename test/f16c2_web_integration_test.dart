// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:cloud_functions_platform_interface/cloud_functions_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/screens/finance/manual_cash_screen.dart';
import 'package:store_connect/services/cash_check_service.dart';
import 'package:store_connect/services/cash_management.dart';
import 'package:store_connect/services/cash_management_pdf.dart';

const store='yeq1EoG6PNUseAEojwa8';
class _Core extends MockFirebaseApp {
 @override Future<List<CoreInitializeResponse>> initializeCore() async => [];
 @override Future<CoreInitializeResponse> initializeApp(String name, CoreFirebaseOptions options) async => CoreInitializeResponse(name:name, options:options, pluginConstants:{});
}
class _User extends Fake with MockPlatformInterfaceMixin implements UserPlatform {@override String get uid=>'synthetic';}
class _Auth extends FirebaseAuthPlatform {
 @override FirebaseAuthPlatform delegateFor({required FirebaseApp app})=>this;
 @override FirebaseAuthPlatform setInitialValues({dynamic currentUser,String? languageCode})=>this;
 @override UserPlatform get currentUser=>_User();
 @override Stream<UserPlatform?> authStateChanges()=>Stream.value(currentUser).asBroadcastStream();
}
class _Functions extends FirebaseFunctionsPlatform {
 _Functions():super(null,'us-central1');Completer<void>? admissionGate; bool enabled=true,fail=false;final calls=<String>[];
 @override FirebaseFunctionsPlatform delegateFor({FirebaseApp? app,required String region})=>this;
 @override HttpsCallablePlatform httpsCallable(String? origin,String name,HttpsCallableOptions options)=>_Call(this,name,options);
}
class _Call extends HttpsCallablePlatform {
 final _Functions fake;_Call(this.fake,String name,HttpsCallableOptions options):super(fake,null,name,options,null);
 @override Future<dynamic> call([dynamic parameters])async{
 fake.calls.add(name!);
 if(name=='getF15AdmissionV1'){if(fake.admissionGate != null) await fake.admissionGate!.future; if(fake.fail)throw StateError('synthetic unavailable');return {'enabled':fake.enabled,'projectId':'store-connect-app','storeId':store};}
 if(name=='getCashDayStateV1')return {'status':'ready','businessDate':parameters['businessDate'],'timezonePolicy':cashTimezonePolicy,'revision':1,'referenceHash':'a'*64,'summary':summary(),'history':[]};
 throw StateError('Unexpected callable; no remote transport: $name');
 }
}
Map<String,dynamic> summary()=>{'sales':{'Dinheiro':0,'PIX':0,'Cartão de crédito':0,'Cartão de débito':0,'Fiado':0,'Não classificado':0},'debtByMethod':{'Dinheiro':0,'PIX':0,'Cartão de crédito':0,'Cartão de débito':0,'Não classificado':0},'manualInByMethod':{'Dinheiro':0,'PIX':0,'Cartão de crédito':0,'Cartão de débito':0,'Não classificado':0},'manualOutByMethod':{'Dinheiro':0,'PIX':0,'Cartão de crédito':0,'Cartão de débito':0,'Não classificado':0},'totalSales':0,'debtReceived':0,'cashSales':0,'cashDebt':0,'otherCashIn':0,'cashOut':0,'unclassifiedMovements':0,'openingCents':0,'netCash':0,'expectedCash':0};
class _Firestore extends FirebaseFirestorePlatform {
 _Firestore():super(appInstance:Firebase.app(),databaseChoice:'(default)');
 DocumentSnapshotPlatform snapshot(String p)=>DocumentSnapshotPlatform(this,p,p.startsWith('users/')?{'storeId':store,'role':'admin','accessStatus':'active'}:{'name':'Synthetic'},InternalSnapshotMetadata(hasPendingWrites:false,isFromCache:false));
 QuerySnapshotPlatform rows(String p)=>QuerySnapshotPlatform([],[],SnapshotMetadataPlatform(false,false));
 @override FirebaseFirestorePlatform delegateFor({required FirebaseApp app,required String databaseId})=>this;
 @override CollectionReferencePlatform collection(String p)=>_Collection(this,p);
 @override DocumentReferencePlatform doc(String p)=>_Document(this,p);
}
class _Collection extends CollectionReferencePlatform {
 final _Firestore fake;_Collection(this.fake,String p):super(fake,p);
 @override Map<String,dynamic> get parameters=>{'orderBy':<List<dynamic>>[],'where':<List<dynamic>>[]};
 @override DocumentReferencePlatform doc([String? p])=>_Document(fake,'$path/${p??'id'}');
 @override QueryPlatform orderBy(Iterable<List<dynamic>> orders)=>this;
 @override QueryPlatform where(List<List<dynamic>> conditions)=>this;
 @override QueryPlatform limit(int limit)=>this;
 @override Future<QuerySnapshotPlatform> get([GetOptions options=const GetOptions()])async=>fake.rows(path);
 @override Stream<QuerySnapshotPlatform> snapshots({bool includeMetadataChanges=false,required ListenSource listenSource})=>Stream.value(fake.rows(path));
}
class _Document extends DocumentReferencePlatform {
 final _Firestore fake;_Document(this.fake,String p):super(fake,p);
 @override CollectionReferencePlatform collection(String p)=>_Collection(fake,'$path/$p');
 @override Future<DocumentSnapshotPlatform> get([GetOptions options=const GetOptions()])async=>fake.snapshot(path);
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();late _Functions functions;
 setUpAll(()async{TestFirebaseCoreHostApi.setUp(_Core());await Firebase.initializeApp(options:const FirebaseOptions(apiKey:'synthetic',appId:'1:123:web:test',messagingSenderId:'123',projectId:'store-connect-app'));AppConfiguration.configure(AppEnvironment.production);FirebaseAuthPlatform.instance=_Auth();FirebaseFirestorePlatform.instance=_Firestore();functions=_Functions();FirebaseFunctionsPlatform.instance=functions;});
 testWidgets('production composition routes admission, fallback, failure and disable without commercial writes',(tester)async{
  tester.view.physicalSize=const Size(1365,1000);tester.view.devicePixelRatio=1;addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  Future<void> show()async{await tester.pumpWidget(const MaterialApp(home:ManualCashScreen(storeId:store)));await tester.pump();await tester.pump(const Duration(milliseconds:300));}
  functions.admissionGate=Completer<void>(); await tester.pumpWidget(const MaterialApp(home:ManualCashScreen(storeId:store))); await tester.pump(); expect(find.byType(CircularProgressIndicator),findsOneWidget); expect(find.text('Últimos lançamentos — histórico preservado'),findsNothing); expect(find.text('Gestão de caixa'),findsNothing); functions.admissionGate!.complete(); functions.admissionGate=null; await tester.pumpWidget(const SizedBox.shrink());
  functions.enabled=false;await show();expect(find.text('Últimos lançamentos — histórico preservado'),findsOneWidget);expect(find.text('Gestão de caixa'),findsNothing);
  await tester.pumpWidget(const SizedBox.shrink());functions.enabled=true; await show(); expect(find.descendant(of: find.byType(AppBar), matching: find.text('Gestão de caixa')),findsOneWidget);expect(functions.calls,contains('getCashDayStateV1'));
  functions.enabled=false;await tester.tap(find.byTooltip('Atualizar admissão'));await tester.pump();await tester.pump(const Duration(milliseconds:100));expect(find.text('Gestão de caixa'),findsNothing);
  await tester.pumpWidget(const SizedBox.shrink());functions.fail=true;await show();expect(find.text('Gestão de caixa'),findsNothing);expect(find.text('Últimos lançamentos — histórico preservado'),findsOneWidget);
  expect(functions.calls.where((n)=>n.startsWith('record')||n.startsWith('confirm')),isEmpty);await tester.pumpWidget(const SizedBox.shrink());
 });
 test('PDF consumes same synthetic authoritative summary',()async{final period=CashPeriod(DateTime(2026,12,18),DateTime(2026,12,18));final base=CashSummary.project(project:'store-connect-app',storeId:store,period:period,records:[]);final bytes=await cashManagementPdf(summary:CashSummary.authoritative(base,summary()),period:period,storeName:'Synthetic');expect(String.fromCharCodes(bytes.take(4)),'%PDF');});
}
