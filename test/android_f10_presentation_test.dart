// Native composition only: no payment, device, network or printing side effect.
// ignore_for_file: depend_on_referenced_packages
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_connect/firebase/app_check_policy.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'pilot_web_checkout_test.dart' show DemoCore,SyntheticAuth;
import 'pilot_web_transport_test.dart' show MemoryIntents;
import 'support/sales_characterization_firestore.dart';
import 'fixtures/sales_characterization_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const scope={'projectId':'store-connect-hml','storeId':'synthetic-store','uid':'synthetic-owner'};
  setUpAll(()async {
    TestFirebaseCoreHostApi.setUp(DemoCore());await Firebase.initializeApp();
    FirebaseAuthPlatform.instance=SyntheticAuth();
    final db=SalesCharacterizationFirestore();FirebaseFirestorePlatform.instance=db;
    db.docs['stores/synthetic-store']={'subscriptionStatus':'active','subscriptionType':'pro'};
    SharedPreferences.setMockInitialValues({'fiado_enabled':true});
  });
  test('Android release and profile retain Play Integrity; HML debug cannot cross into PROD',() {
    expect(androidAppCheckProvider(debugBuild:false),isA<AndroidPlayIntegrityProvider>());
    expect(()=>androidAppCheckProvider(debugBuild:false,hmlDebugRequested:true,
      environment:AppEnvironment.production,flavor:'prod',projectId:'store-connect-app'),throwsStateError);
    expect(androidAppCheckProvider(debugBuild:false,hmlDebugRequested:true,
      environment:AppEnvironment.hml,flavor:'hml',projectId:'store-connect-hml'),isA<AndroidDebugProvider>());
  });
  for(final size in [const Size(390,844),const Size(390,360)]) {
    testWidgets('same shared mixed checkout is responsive on Android $size',(tester)async {
      await tester.binding.setSurfaceSize(size);
      final cart=CartProvider()..addItem(characterizationProduct(price:5));
      cart.addVariant(VariantSaleChoice(scope:scope,productId:'shirt',variantId:'blue-p',name:'Azul / P',
        unitPriceCents:1000,availableQuantity:5,epoch:4,admissionContract:'f10-independent-online-1',
        platform:'android-online',saleSchemaVersion:5,features:const ['mixed','split','deferred']));
      final calls=<String>[];
      await tester.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:Scaffold(body:Builder(
        builder:(context)=>TextButton(onPressed:()=>showModalBottomSheet<void>(context:context,isScrollControlled:true,
          builder:(_)=>PaymentOptionsSheet(storeId:'synthetic-store',notes:'',
            variantSaleFactory:(_)async=>VariantSaleAccess(store:MemoryIntents(),scope:scope,currentScope:()async=>scope,
              call:(name,_)async{calls.add(name);throw StateError('No sale permitted');}))),child:const Text('Open')))))));
      await tester.tap(find.text('Open'));await tester.pumpAndSettle();
      expect(find.byType(PaymentOptionsSheet),findsOneWidget);
      expect(find.text('Consultar venda protegida (sem reenviar)'),findsNothing);
      expect(find.text('Dinheiro').hitTestable(),findsOneWidget);
      final scroll=find.byKey(const ValueKey('payment-options-scroll'));
      if(size.height<500) {await tester.drag(scroll,const Offset(0,-500));await tester.pumpAndSettle();}
      expect(find.text('Crédito / A Prazo').hitTestable(),findsOneWidget);
      expect(find.text('Cancelar').hitTestable(),findsOneWidget);
      expect(calls,isEmpty);expect(cart.hasVariants,isTrue);expect(cart.simpleItemCount,1);
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox());await tester.binding.setSurfaceSize(null);cart.dispose();
    });
  }
}
