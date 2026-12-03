import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/services/variant_label.dart';
import 'package:store_connect/services/variant_product_management.dart';
import 'package:store_connect/services/variant_product_registration.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/widgets/variant_product_management_dialog.dart';
import 'package:store_connect/widgets/variant_sale_widgets.dart';
import 'pilot_web_transport_test.dart' show MemoryIntents;

const scope = {'projectId':'demo-variant-release','storeId':'synthetic-store','uid':'synthetic-user'};
const definitions = [
  {'attributeId':'color','label':'Cor','values':[{'valueId':'blue','label':'Azul'}]},
  {'attributeId':'size','label':'Tamanho','values':[{'valueId':'small','label':'P'}]},
];
const attributes = [{'attributeId':'color','valueId':'blue'},{'attributeId':'size','valueId':'small'}];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final code in ['failed-precondition','permission-denied','unauthenticated','unavailable']) {
    test('$code remains distinct from a claim of being offline', () async {
      final store=MemoryIntents();
      final access=VariantSaleAccess(store:store,scope:scope,currentScope:()async=>scope,
        call:(_,__)async=>throw FirebaseException(plugin:'cloud_functions',code:code));
      try {await access.choices('shirt');fail('must fail closed');}
      on StateError catch(error) {
        expect(error.message, isNot(contains('requer conexão online')));
        if(code=='failed-precondition')expect(error.message,contains('recusa do servidor'));
        if(code=='unavailable')expect(error.message,contains('disponibilidade do serviço'));
      }
      expect(store.values,isEmpty);
    });
  }
  testWidgets('management derives color/size from identities and preserves stock labels', (tester) async {
    final store=MemoryIntents();
    final state={'status':'available','scope':scope,'productId':'shirt','canMutate':true,
      'f10Admission':{'contract':'f10-independent-online-1','epoch':1},'fingerprint':'unchanged',
      'rows':[
        {'variantId':null,'data':{'name':'Camiseta','attributeDefinitions':definitions,'isArchived':false},'commercial':{'configuration':{}}},
        {'variantId':'blue-small','data':{'attributes':attributes,'quantidade':5,'isArchived':false},'commercial':{'configuration':{}}},
      ]};
    final transport=VariantProductRegistration(store:store,scope:scope,currentScope:()async=>scope,
      call:(endpoint,_)async {expect(endpoint,'getVariantProductManagementStateV1');return state;});
    await tester.pumpWidget(MaterialApp(home:VariantProductManagementDialog(storeId:'synthetic-store',productId:'shirt',
      factory:(_)async=>VariantProductManagement(transport))));
    await tester.pumpAndSettle();
    expect(find.text('Cor: Azul · Tamanho: P'),findsOneWidget);
    expect(find.textContaining('Saldo 5'),findsOneWidget);
    expect(find.text('Variante'),findsNothing);
    expect(store.values,isEmpty);
    expect(variantAttributeLabel({'name':'Nome preservado'},const []),'Nome preservado');
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('existing selection, cart, online payment and receipt offer keep the same flow', (tester) async {
    final store=MemoryIntents(),cart=CartProvider(),calls=<String>[];
    Map<String,dynamic>? saved;var receiptOffers=0;
    final access=VariantSaleAccess(store:store,scope:scope,currentScope:()async=>scope,call:(endpoint,command)async {
      calls.add(endpoint);
      if(endpoint=='getVariantSaleChoicesV1')return {'status':'available','scope':scope,'productId':'shirt',
        'f10Admission':{'contract':'f10-independent-online-1','epoch':2},'variants':[
          {'status':'available','productId':'shirt','variantId':'blue-small','name':'Camiseta — Cor: Azul · Tamanho: P','unitPriceCents':3000,'availableQuantity':5}]};
      if(endpoint=='getVariantSaleResultV1')return saved??{'status':'not-recorded','saleId':command['saleId']};
      expect(endpoint,'confirmVariantSaleV1');expect(command['f10Admission']['epoch'],2);
      saved={'status':'confirmed','saleId':command['saleId'],'totalCents':3000};return saved!;
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:Scaffold(body:Builder(builder:(context)=>Column(children:[
      VariantParentSaleCard(storeId:'synthetic-store',productId:'shirt',name:'Camiseta',factory:(_)async=>access),
      TextButton(onPressed:()=>showDialog<void>(context:context,builder:(_)=>Dialog(child:VariantSalePayment(
        storeId:'synthetic-store',notes:'',factory:(_)async=>access,viewReceipt:(_,id)async{expect(id,saved!['saleId']);receiptOffers++;}))),child:const Text('Finalizar')),
    ]))))));
    await tester.tap(find.byKey(const ValueKey('select-variants-shirt')));await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choose-variant-blue-small')));await tester.pumpAndSettle();
    expect(cart.variantItems.single.choice.variantId,'blue-small');expect(cart.variantItems.single.choice.name,contains('Cor: Azul'));
    await tester.tap(find.text('Finalizar'));await tester.pumpAndSettle();
    await tester.tap(find.text('PIX'));await tester.pumpAndSettle();
    expect(calls,['getVariantSaleChoicesV1','getVariantSaleResultV1','confirmVariantSaleV1']);
    expect(receiptOffers,1);expect(cart.hasVariants,false);expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());cart.dispose();
  });
}
