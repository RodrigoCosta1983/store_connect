import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/data/local/sale_mutation_store_native.dart';
import 'package:store_connect/data/local/variant_intent_store_native.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/services/variant_product_registration.dart';
import 'package:store_connect/services/variant_catalog_summary.dart';
import 'package:store_connect/services/prod_f10_target.dart';
import 'package:store_connect/services/pharmacy_pending_guard.dart';
import 'package:store_connect/services/variant_product_management.dart';

const scope = {'projectId':'store-connect-hml','storeId':'android-f10-farma-hml','uid':'synthetic-owner'};
VariantSaleChoice choice({String platform='android-online'}) => VariantSaleChoice(
  scope:scope,productId:'shirt',variantId:'blue-p',name:'Azul / P',unitPriceCents:1000,
  availableQuantity:5,epoch:4,admissionContract:independentF10Contract,
  saleSchemaVersion:5,platform:platform,features:const ['mixed','split','deferred']);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  setUp(() { temp=Directory.systemTemp.createTempSync('f10-synthetic-sqlite-'); });
  tearDown(() { temp.deleteSync(recursive:true); });
  test('native build refuses Web permission before quotes, image upload or durable intent',() async {
    expect(isF10AndroidCandidate,isTrue);
    final variants=SqliteVariantIntentStore('${temp.path}/variants.sqlite');
    var uploads=0;
    final registration=VariantProductRegistration(store:variants,scope:scope,currentScope:()async=>scope,
      call:(_,__)async=>{'available':true,'scope':scope,'f10Admission':{'contract':independentF10Contract,'epoch':1}});
    await expectLater(registration.prepare({'scope':scope},resolveParentPhoto:()async{uploads++;return 'https://example.com/a.jpg';}),throwsStateError);
    expect(uploads,0);expect(await variants.keys(''),isEmpty);
    final sales=SqliteSaleMutationStore('${temp.path}/sales.sqlite');
    final access=VariantSaleAccess(store:sales,scope:scope,currentScope:()async=>scope,call:(_,__)async=>{'platform':'web-online'});
    await expectLater(access.choices('shirt'),throwsStateError);
    await expectLater(access.prepare([VariantSaleLine(choice(platform:'web-online'),1)],'Dinheiro',''),throwsStateError);
    expect(await sales.keys(''),isEmpty);
    await access.close();await registration.close();
  });
  test('SQLite lifecycle preserves uncertain native command across reopen and never resends',() async {
    final path='${temp.path}/sales.sqlite', calls=<String>[];
    var sales=SqliteSaleMutationStore(path);
    for(final key in ['synthetic-protected-one','synthetic-protected-two']) {
      await sales.compareAndSet(key,null,'original:$key');
    }
    VariantSaleAccess open(SqliteSaleMutationStore db) => VariantSaleAccess(store:db,scope:scope,currentScope:()async=>scope,
      call:(name,command)async{calls.add(name);if(name=='confirmVariantSaleV1')throw StateError('Synthetic interrupted response');
        return {'status':'not-recorded','saleId':command['saleId']};});
    var access=open(sales);
    await access.prepare([VariantSaleLine(choice(),1)],'Dinheiro','');
    await expectLater(access.recover(allowSend:true),throwsStateError);
    final before=await access.pending(), command=jsonEncode(before!['command']);
    expect(before['status'],'unknown');
    await access.close();await access.close();
    sales=SqliteSaleMutationStore(path);access=open(sales);
    expect(jsonEncode((await access.pending())!['command']),command);
    await access.recover(allowSend:true);
    expect(calls.where((name)=>name=='confirmVariantSaleV1').length,1);
    await expectLater(access.prepare([VariantSaleLine(choice(),1)],'Dinheiro',''),throwsStateError);
    for(final key in ['synthetic-protected-one','synthetic-protected-two']) {
      expect(await sales.read(key),'original:$key');
    }
    await access.close();
  });
  test('HML catalog projection accepts only its own project identity',() {
    final profile={'schemaVersion':1,'identity':{'projectId':scope['projectId'],'storeId':scope['storeId'],
      'productId':'shirt','variantId':null,'kind':'variantParent'},'configuration':{'priceCents':1000,'imageUrl':'https://example.com/shirt.jpg'}};
    final summary=VariantCatalogSummary.fromRows(storeId:scope['storeId']!,productId:'shirt',
      parentProfile:profile,variants:{},profiles:{},projectId:scope['projectId']!);
    expect(summary.minimumPriceCents,1000);expect(summary.imageUrl,'https://example.com/shirt.jpg');
    expect(()=>VariantCatalogSummary.fromRows(storeId:scope['storeId']!,productId:'shirt',parentProfile:profile,variants:{},profiles:{}),throwsFormatException);
  });
  test('native borrowed SQLite guard blocks new effects and leaves both protected records unchanged',() async {
    final variants=SqliteVariantIntentStore('${temp.path}/variants.sqlite'),sales=SqliteSaleMutationStore('${temp.path}/sales.sqlite');
    final originals={for(final id in ['one','two']) id:jsonEncode({'scope':scope,'status':'unknown','command':{'requestId':'synthetic-$id'}})};
    for(final item in originals.entries) {await variants.compareAndSet(item.key,null,item.value);}
    var calls=0;
    final origin=VariantProductRegistration(store:variants,scope:scope,currentScope:()async=>scope,
      newOperationGuard:()=>inspectPharmacyBrowserQueues(scope,borrowedSales:sales,borrowedVariants:variants,sdkHasPendingWrites:()async=>false),
      call:(name,data)async{calls++;return {};});
    final access=await VariantSaleAccess.open(scope['storeId']!,registrationFactory:(_)async=>origin,saleStoreFactory:()async=>sales);
    await expectLater(access.prepare([VariantSaleLine(choice(),1)],'Dinheiro',''),throwsStateError);
    expect(calls,0);expect(await sales.keys(''),isEmpty);
    for(final item in originals.entries) {expect(await variants.read(item.key),item.value);}
    await access.close();
  });
  test('native manager keeps legacy Web state read-only before photo resolution',() async {
    final variants=SqliteVariantIntentStore('${temp.path}/variants.sqlite');
    final transport=VariantProductRegistration(store:variants,scope:scope,currentScope:()async=>scope,
      call:(name,data)async=>{'status':'available','scope':scope,'productId':'shirt','canMutate':true,
        'f10Admission':{'contract':independentF10Contract,'epoch':1}});
    final manager=VariantProductManagement(transport),state=await VariantProductManagement(transport).load('shirt');
    expect(state['canMutate'],false);
    var uploads=0;
    await expectLater(manager.prepare(state,null,'editParent',{},'synthetic',resolveParentPhoto:()async{uploads++;return 'https://example.com/a.jpg';}),throwsStateError);
    expect(uploads,0);expect(await variants.keys(''),isEmpty);await transport.close();
  });
}
