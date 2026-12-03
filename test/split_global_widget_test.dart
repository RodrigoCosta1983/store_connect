// Synthetic SDK boundary reused; no existing test main() is invoked.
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
import 'package:store_connect/widgets/payment_options_sheet.dart';
import 'package:store_connect/widgets/split_payment_dialog.dart';
import 'fixtures/sales_characterization_fixtures.dart';
import 'support/sales_characterization_firestore.dart';
import 'pilot_web_checkout_test.dart' show DemoCore, SyntheticAuth;
import 'split_global_client_test.dart' show checkout;
import 'split_global_support.dart' as fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SalesCharacterizationFirestore database;
  setUpAll(() async {
    TestFirebaseCoreHostApi.setUp(DemoCore()); await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = SyntheticAuth();
    FieldValueFactoryPlatform.instance = SalesFieldValues();
    database = SalesCharacterizationFirestore(); FirebaseFirestorePlatform.instance = database;
  });
  for (final storeId in ['isolated-alpha', 'isolated-beta']) {
    testWidgets('$storeId offers the existing split dialog without a pharmacy ID', (tester) async {
      tester.view.physicalSize = const Size(1200, 1400); tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize); addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({}); database.docs.clear(); database.commits.clear();
      database.docs['stores/$storeId'] = {'subscriptionStatus': 'active', 'subscriptionType': 'pro'};
      final cart = CartProvider()..addItem(characterizationProduct(price: 10));
      final backend = fixture.FakeBackend();
      await tester.pumpWidget(ChangeNotifierProvider.value(value: cart, child: MaterialApp(home: Scaffold(
        body: PaymentOptionsSheet(storeId: storeId, notes: '', webSplitFactory: (id) async =>
          checkout(backend, fixture.MemoryAtomic(), scope: {'projectId': 'demo-web-split', 'storeId': id, 'uid': 'owner'})),
      ))));
      await tester.pumpAndSettle();
      final option = find.text('Dividir pagamento'); expect(option, findsOneWidget);
      await tester.ensureVisible(option); await tester.tap(option); await tester.pumpAndSettle();
      expect(find.byType(SplitPaymentDialog), findsOneWidget);
      expect(find.byKey(const ValueKey('split-amount-Dinheiro')), findsOneWidget);
      expect(find.byKey(const ValueKey('split-amount-Cartão de crédito')), findsOneWidget);
      expect(backend.writes, 0); expect(database.commits, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink()); cart.dispose();
    });
  }
}
