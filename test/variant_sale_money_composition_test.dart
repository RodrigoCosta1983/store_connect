// Only the newly corrected resource composition; no production IO.
// ignore_for_file: depend_on_referenced_packages
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/services/variant_product_registration.dart';
import 'package:store_connect/services/pharmacy_pending_guard.dart';
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'package:store_connect/widgets/post_sale_receipt_prompt.dart';
import 'pilot_web_checkout_test.dart' show DemoCore,SyntheticAuth;
import 'support/sales_characterization_firestore.dart';
import 'variant_sale_resource_lifetime_test.dart' show LifecycleStore,scope,choice;

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  late SalesCharacterizationFirestore db;
  setUpAll(()async{TestFirebaseCoreHostApi.setUp(DemoCore());await Firebase.initializeApp();
    FirebaseAuthPlatform.instance=SyntheticAuth();db=SalesCharacterizationFirestore();FirebaseFirestorePlatform.instance=db;});
  testWidgets('Dinheiro finalizes through the actual opener and normal receipt with a live guard resource',(tester)async{
    SharedPreferences.setMockInitialValues({'fiado_enabled':true});
    db.docs['stores/synthetic-store']={'subscriptionStatus':'active','subscriptionType':'pro'};
    final cart=CartProvider()..addVariant(choice()),registration=LifecycleStore(),sales=LifecycleStore(),calls=<String>[];
    final origin=VariantProductRegistration(store:registration,scope:scope,currentScope:()async=>scope,
      newOperationGuard:()=>inspectPharmacyBrowserQueues(scope,borrowedSales:sales,borrowedVariants:registration,sdkHasPendingWrites:()async=>false),
      call:(name,data)async{calls.add(name);return {'status':name=='getVariantSaleResultV1'?'not-recorded':'confirmed',
        'saleId':data['saleId'],'totalCents':1000};});
    await tester.binding.setSurfaceSize(const Size(1000,1000));
    await tester.pumpWidget(ChangeNotifierProvider.value(value:cart,child:MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      child:const Text('Finalizar venda'),onPressed:()=>showModalBottomSheet<bool>(context:context,isScrollControlled:true,
        builder:(_)=>PaymentOptionsSheet(storeId:'synthetic-store',notes:'',variantSaleFactory:(storeId)=>VariantSaleAccess.open(storeId,
          registrationFactory:(_)async=>origin,saleStoreFactory:()async=>sales)))))))));
    await tester.tap(find.text('Finalizar venda'));await tester.pumpAndSettle();
    expect(registration.closed,false);
    await tester.tap(find.text('Dinheiro'));await tester.pumpAndSettle();
    expect(calls,['getVariantSaleResultV1','confirmVariantSaleV1']);expect(cart.itemCount,0);
    expect(find.byType(PostSaleReceiptDialog),findsOneWidget);expect(db.commits,isEmpty);
    expect(registration.closed,false);
    await tester.tap(find.text('Não, finalizar'));await tester.pumpAndSettle();
    expect(find.byType(PaymentOptionsSheet),findsNothing);expect(registration.closes,1);expect(sales.closes,1);
    await tester.pumpWidget(const SizedBox());await tester.binding.setSurfaceSize(null);cart.dispose();
  });
}
