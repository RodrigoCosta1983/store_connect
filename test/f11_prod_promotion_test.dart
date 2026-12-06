import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/services/product_label_availability.dart';
import 'package:store_connect/services/product_label_access.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/product_code_scanner.dart';
import 'package:store_connect/services/sale_variant_search_reader.dart';
import 'package:store_connect/services/sale_product_search.dart';

const farm='MKbZSI6ncHYZAEmFvCv9', aminah='yeq1EoG6PNUseAEojwa8';
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 AppConfiguration.configure(AppEnvironment.production);
 setUp(()=>debugDefaultTargetPlatformOverride=TargetPlatform.android);
 tearDown((){debugDefaultTargetPlatformOverride=null;TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ProductCodeScanner.channel,null);});
 test('nominal stores, platforms, unknown environment and HML preservation',(){
  for(final store in [farm,aminah]){
   expect(productLabelAvailability(projectId:'store-connect-app',storeId:store,web:true),true);
   expect(productLabelAvailability(projectId:'store-connect-app',storeId:store,web:false),false);
   expect(productCodeScannerAvailable(projectId:'store-connect-app',storeId:store,web:false,platform:TargetPlatform.android),true);
   expect(productCodeScannerAvailable(projectId:'store-connect-app',storeId:store,web:true,platform:TargetPlatform.android),false);
   expect(saleCodSearchEnabledForStore(store),true);
  }
  for(final store in ['', 'other',farm.toLowerCase()]){
   expect(productLabelAvailability(projectId:'store-connect-app',storeId:store,web:true),false);
   expect(productCodeScannerAvailable(projectId:'store-connect-app',storeId:store,web:false,platform:TargetPlatform.android),false);
   expect(saleCodSearchEnabledForStore(store),false);
  }
  for(final platform in [TargetPlatform.iOS,TargetPlatform.linux,TargetPlatform.windows,TargetPlatform.macOS]){
   expect(productCodeScannerAvailable(projectId:'store-connect-app',storeId:farm,web:false,platform:platform),false);
   debugDefaultTargetPlatformOverride=platform;expect(saleCodSearchEnabledForStore(farm),false);
  }
  expect(productLabelScopeAllowed('unknown',farm),false);
  expect(productLabelAvailability(projectId:'store-connect-hml',storeId:'model',web:true),true);
  expect(productCodeScannerAvailable(projectId:'store-connect-hml',storeId:'model',web:false,platform:TargetPlatform.android),true);
 });
 test('store switches reject unauthorized scope and label session identity stays exact',(){
  for(final store in [farm,'other',aminah,'']){
   expect(saleCodSearchEnabledForStore(store),[farm,aminah].contains(store));
   expect(productLabelsEnabledForStore(store),false); // Android label entry remains unavailable.
  }
  final data=ProductLabelData(scope:const LabelScope('store-connect-app','u',farm),productId:'p',storeName:'Loja',name:'Camiseta',cod:'000123',priceCents:1000);
  expect(data.cod,'000123');
  expect(data.scope.same(const LabelScope('store-connect-app','u',aminah)),false);
  expect(data.scope.same(const LabelScope('store-connect-app','v',farm)),false);
  expect(()=>ProductLabelData(scope:const LabelScope('store-connect-app','u','other'),productId:'p',storeName:'Loja',name:'P',cod:'1',priceCents:1),throwsFormatException);
 });
 test('scanner passes nominal store, fills text only and rejects late session/store callback',()async{
  final calls=<MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ProductCodeScanner.channel,(call)async{calls.add(call);return ' 000az_p ';});
  for(final store in [farm,aminah]){
   final scanner=ProductCodeScanner(storeId:store);String? value;
   expect((await scanner.scan(currentScope:()=>'u/$store',apply:(v)=>value=v)).status,CodeScanStatus.success);
   expect(value,'000AZ_P');expect(calls.last.arguments,{'storeId':store});scanner.dispose();
  }
  for(final changed in ['u/$aminah','other-user/$farm',null]){
   final pending=Completer<Object?>();String? scope='u/$farm';var applied=false;
   final scanner=ProductCodeScanner(storeId:farm,read:()=>pending.future);
   final future=scanner.scan(currentScope:()=>scope,apply:(_)=>applied=true);
   scope=changed;pending.complete('000123');
   expect((await future).status,CodeScanStatus.sessionChanged);expect(applied,false);scanner.dispose();
  }
  var reads=0;final denied=ProductCodeScanner(storeId:'other',read:()async{reads++;return '123';});
  expect((await denied.scan(currentScope:()=>'u/other',apply:(_)=>fail('Denied store applied'))).status,CodeScanStatus.unavailable);expect(reads,0);denied.dispose();
 });
 test('manual search retains leading zeros, distinct variants and invalidates old store coverage',()async{
  final stream=StreamController<SaleVariantSearchPage>();var reads=0;
  final search=SaleProductSearch(storeId:farm,reader:(_){reads++;return stream.stream;});
  final parent=<String,dynamic>{'name':'Camiseta','productKind':'variantParent'};
  expect(search.matches('p',{'name':'Café','cod':'000123'},'000123'),true);
  expect(search.matches('p',{'name':'Café','cod':'000123'},'123x'),false);
  search.syncParents({'shirt':parent},confirmed:true);
  stream.add(SaleVariantSearchPage(storeId:farm,productId:'shirt',rows:{'blue':{'productId':'shirt','variantSchemaVersion':1,'cod':'000AZ_P'},'duplicate':{'productId':'shirt','variantSchemaVersion':1,'cod':'000AZ_P'}},fromServer:true));
  await Future<void>.delayed(Duration.zero);
  expect(search.selectionFilter('shirt',parent,'000az_p').length,2);expect(search.partial,false);
  for(var i=0;i<20;i++)search.syncParents({'shirt':parent},confirmed:true);expect(reads,1);
  stream.add(SaleVariantSearchPage(storeId:aminah,productId:'shirt',rows:{},fromServer:true));
  await Future<void>.delayed(Duration.zero);expect(search.partial,true);expect(search.variantLabels('shirt','000AZ_P'),isEmpty);
  search.invalidate();expect(search.variantLabels('shirt','000AZ_P'),isEmpty);search.dispose();await stream.close();
 });
}
