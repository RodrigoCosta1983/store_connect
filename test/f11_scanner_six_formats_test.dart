import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/services/product_code_scanner.dart';
import 'package:store_connect/services/sale_product_search.dart';

// Simulated native return values: these tests do not claim physical scanning.
const samples = <String,String>{
  'CODE_128':'000AZ_P', 'QR_CODE':'000AZ_P',
  'EAN_13':'4006381333931', 'EAN_8':'96385074',
  'UPC_A':'036000291452', 'UPC_E':'04252614',
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {AppConfiguration.configure(AppEnvironment.hml);debugDefaultTargetPlatformOverride=TargetPlatform.android;});
  tearDown(() {debugDefaultTargetPlatformOverride=null;TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ProductCodeScanner.channel,null);});
  for(final sample in samples.entries) {
    test('${sample.key}: actual channel preserves textual COD and existing search finds simple/variant',()async {
      final calls=<MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ProductCodeScanner.channel,(call)async {calls.add(call);return sample.value;});
      final scanner=ProductCodeScanner(storeId:'hml-only-store');String? query;
      expect((await scanner.scan(currentScope:()=>'hml/u/hml-only-store',apply:(v)=>query=v)).status,CodeScanStatus.success);
      expect(query,sample.value);expect(calls.single.method,'scanCode128');expect(calls.single.arguments,{'storeId':'hml-only-store'});
      final stream=StreamController<SaleVariantSearchPage>();var reads=0;
      final search=SaleProductSearch(storeId:'hml-only-store',reader:(_){reads++;return stream.stream;});
      final parent=<String,dynamic>{'name':'Camiseta','productKind':'variantParent'};
      expect(search.matches('simple',{'name':'Simple','cod':sample.value},query!),true);
      expect(search.matches('other',{'name':'Other','cod':'NOT_THIS_CODE'},query!),false);
      expect(search.matches('barcode-only',{'name':'Other','barcode':sample.value},query!),false);
      search.syncParents({'shirt':parent},confirmed:true);
      stream.add(SaleVariantSearchPage(storeId:'hml-only-store',productId:'shirt',rows:{'blue':{'productId':'shirt','variantSchemaVersion':1,'cod':sample.value},'duplicate':{'productId':'shirt','variantSchemaVersion':1,'cod':sample.value}},fromServer:true));
      await Future<void>.delayed(Duration.zero);
      expect(search.matches('shirt',parent,query!),true);
      expect(search.selectionFilter('shirt',parent,query!).keys,unorderedEquals(['blue','duplicate']));
      expect(search.variantLabels('shirt','MISSING_CODE'),isEmpty);expect(search.partial,false);
      for(var i=0;i<10;i++)search.syncParents({'shirt':parent},confirmed:true);
      expect(reads,1); // Typing/search does not create per-key remote readers.
      stream.add(SaleVariantSearchPage(storeId:'another-store',productId:'shirt',rows:{},fromServer:true));
      await Future<void>.delayed(Duration.zero);
      expect(search.partial,true);expect(search.variantLabels('shirt',query!),isEmpty);
      search.dispose();await stream.close();scanner.dispose();
    });
  }
  test('UPC/EAN representations remain unchanged; no numeric conversion or automatic zero alias',()async {
    for(final raw in ['036000291452','0036000291452','00001234','0123456789012']) {
      final scanner=ProductCodeScanner(storeId:'hml',read:()async=>raw);String? applied;
      final result=await scanner.scan(currentScope:()=>'u/hml',apply:(v)=>applied=v);
      expect(result.cod,raw);expect(applied,raw);scanner.dispose();
    }
    final search=SaleProductSearch(storeId:'hml',reader:(_)=>const Stream.empty());
    expect(search.matches('p',{'cod':'036000291452'},'0036000291452'),false);
    // Existing search is substring-based; it may show both representations.
    expect(search.matches('p',{'cod':'0036000291452'},'036000291452'),true);
    search.dispose();
  });
  test('external/nontext/control contents rejected; cancellation never fills search',()async {
    for(final raw in <Object?>[null,'https://example.invalid/x','www.example.invalid','{"cod":"123"}','bad\u0000',12345,'']) {
      final scanner=ProductCodeScanner(storeId:'hml',read:()async=>raw);var applied=false;
      expect((await scanner.scan(currentScope:()=>'u/hml',apply:(_)=>applied=true)).status,raw==null?CodeScanStatus.cancelled:CodeScanStatus.invalid);
      expect(applied,false);scanner.dispose();
    }
  });
  test('native errors preserve manual fallback',()async {
    for(final entry in {'SCAN_BUSY':CodeScanStatus.busy,'CAMERA_PERMISSION':CodeScanStatus.permission,'INVALID_CODE':CodeScanStatus.invalid,'SCANNER_UNAVAILABLE':CodeScanStatus.unavailable,'PLAY_SERVICES_UNAVAILABLE':CodeScanStatus.playServices,'SCAN_FAILED':CodeScanStatus.failed}.entries) {
      final scanner=ProductCodeScanner(storeId:'hml',read:()async=>throw PlatformException(code:entry.key));
      expect((await scanner.scan(currentScope:()=>'u/hml',apply:(_)=>fail('Must not fill'))).status,entry.value);scanner.dispose();
    }
  });
  test('busy, late session and disposed callbacks remain protected',()async {
    for(final dispose in [false,true]) {
      final pending=Completer<Object?>();var scope='u/hml',applied=false;
      final scanner=ProductCodeScanner(storeId:'hml',read:()=>pending.future);
      final first=scanner.scan(currentScope:()=>scope,apply:(_)=>applied=true);
      expect((await scanner.scan(currentScope:()=>scope,apply:(_)=>fail('Busy'))).status,CodeScanStatus.busy);
      if(dispose)scanner.dispose();else scope='another-user/hml';
      pending.complete('000123');expect((await first).status,CodeScanStatus.sessionChanged);expect(applied,false);
      if(!dispose)scanner.dispose();
    }
  });
}
