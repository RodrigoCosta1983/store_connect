import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/services/f12a_scope.dart';
import 'package:store_connect/services/native_sale_finalization.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/services/variant_catalog_summary.dart';
import 'package:store_connect/widgets/native_sale_completion.dart';
import 'package:store_connect/widgets/post_sale_receipt_prompt.dart';
import 'package:store_connect/widgets/split_payment_dialog.dart';
import 'package:store_connect/widgets/variant_sale_widgets.dart';

class _Core extends MockFirebaseApp {
  @override Future<List<CoreInitializeResponse>> initializeCore() async => [
    CoreInitializeResponse(name: '[DEFAULT]', options: CoreFirebaseOptions(
      apiKey: 'synthetic', projectId: 'store-connect-app', appId: f12AProdAndroidApp,
      messagingSenderId: 'synthetic'), pluginConstants: {}),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async { TestFirebaseCoreHostApi.setUp(_Core()); await Firebase.initializeApp(); });
  bool allowed({String? store = f12AFarmaStore, String? project = 'store-connect-app',
    String? appId = f12AProdAndroidApp, bool web = false,
    TargetPlatform platform = TargetPlatform.android, bool enabled = true}) =>
    f12AAndroidScope(projectId: project, appId: appId, storeId: store,
      isWeb: web, platform: platform, candidateEnabled: enabled);

  test('only the explicitly opted-in Farma Android PROD identity is enabled', () {
    expect(allowed(), isTrue);
    expect(allowed(enabled: false), isFalse);
    expect(f12AForStore(f12AFarmaStore), isTrue);
  });
  test('AMINAH, other stores, missing scope and HML remain outside the rollout', () {
    for (final store in ['yeq1EoG6PNUseAEojwa8', 'another-store', '', null]) {
      expect(allowed(store: store), isFalse);
      expect(f12AForStore(store), isFalse);
    }
    expect(allowed(project: 'store-connect-hml'), isFalse);
    expect(allowed(project: null), isFalse);
  });
  test('Web, other platforms, wrong AppID and mismatched live project fail closed', () {
    expect(allowed(web: true), isFalse);
    for (final platform in TargetPlatform.values.where((p) => p != TargetPlatform.android)) {
      expect(allowed(platform: platform), isFalse);
    }
    expect(allowed(appId: 'wrong-app'), isFalse);
    expect(f12AForStore(f12AFarmaStore, projectId: 'store-connect-hml'), isFalse);
  });
  testWidgets('receipt prefetch rechecks scope when an existing prompt is reused', (t) async {
    var store = f12AFarmaStore, reads = 0, sequence = 0;
    final prompt = PostSaleReceiptPrompt(prefetchSavedSale: true,
      canPrefetch: () => f12AForStore(store),
      loadSavedSale: (_, __) async { reads++; throw StateError('synthetic read failure'); });
    await t.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(body:
      TextButton(onPressed: () => prompt.offer(context, storeId: store,
        saleId: 'synthetic-${sequence++}', serverConfirmed: true), child: const Text('Cupom'))))));
    store = 'yeq1EoG6PNUseAEojwa8';
    await t.tap(find.text('Cupom')); await t.pumpAndSettle();
    expect(reads, 0);
    await t.tap(find.text('Não, finalizar')); await t.pumpAndSettle();
    store = f12AFarmaStore;
    await t.tap(find.text('Cupom')); await t.pumpAndSettle();
    expect(reads, 1);
    await t.tap(find.text('Não, finalizar')); await t.pumpAndSettle();
  });
  for (final entry in <String, bool>{f12AFarmaStore: true, 'yeq1EoG6PNUseAEojwa8': false}.entries) {
    test('summary prices, inherited image and stock remain equivalent ${entry.key}', () {
      Map<String, dynamic> profile(String? id, Map<String, dynamic> config) => {
        'schemaVersion': 1, 'identity': {'projectId': 'store-connect-app',
          'storeId': entry.key, 'productId': 'p', 'variantId': id,
          'kind': id == null ? 'variantParent' : 'variant'}, 'configuration': config,
      };
      final result = VariantCatalogSummary.fromRows(storeId: entry.key, productId: 'p',
        parentProfile: profile(null, {'priceCents': 1000, 'imageUrl': 'https://example.invalid/photo.png'}),
        variants: {
          'a': {'productId': 'p', 'variantSchemaVersion': 1, 'quantidade': 5},
          'b': {'productId': 'p', 'variantSchemaVersion': 1, 'quantidade': 3},
          'c': {'productId': 'p', 'variantSchemaVersion': 1, 'quantidade': 99, 'isArchived': true},
        }, profiles: {'a': profile('a', {}),
          'b': profile('b', {'priceCents': {'mode': 'override', 'value': 1500}})});
      expect(result.quantity, 8); expect(result.minimumPriceCents, 1000);
      expect(result.maximumPriceCents, 1500); expect(result.imageUrl, 'https://example.invalid/photo.png');
    });
    testWidgets('real split selectors preserve target/non-target behavior ${entry.key}', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: SplitPaymentDialog(
        totalCents: 36600, reuseMethodFields: f12AForStore(entry.key)))));
      final before = t.widgetList<DropdownButtonFormField<String>>(find.byType(DropdownButtonFormField<String>)).toList();
      await t.enterText(find.byKey(const ValueKey('split-amount-Dinheiro')), '100,00');
      await t.pump();
      final after = t.widgetList<DropdownButtonFormField<String>>(find.byType(DropdownButtonFormField<String>)).toList();
      expect(identical(before.first, after.first), entry.value);
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmar pagamento')).onPressed, isNull);
      await t.enterText(find.byKey(const ValueKey('split-amount-Cartão de crédito')), '266,00');
      await t.pump();
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmar pagamento')).onPressed, isNotNull);
    });
    testWidgets('confirmed completion is scoped and pending outcome stays explicit ${entry.key}', (t) async {
      var closed = 0;
      await t.pumpWidget(MaterialApp(home: NativeSaleCompletion(
        outcome: NativeSaleOutcome.confirmed, autoFinishConfirmed: f12AForStore(entry.key),
        canAutoFinish: () => true, onClose: () => closed++)));
      await t.pump();
      expect(closed, entry.value ? 1 : 0);
      await t.pump(); expect(closed, entry.value ? 1 : 0);
      closed = 0;
      await t.pumpWidget(MaterialApp(home: NativeSaleCompletion(key: UniqueKey(),
        outcome: NativeSaleOutcome.unknown, autoFinishConfirmed: f12AForStore(entry.key),
        canAutoFinish: () => true, onClose: () => closed++)));
      await t.pump(); expect(closed, 0);
      expect(find.text('Entendi — preservar pendência'), findsOneWidget);
    });
    testWidgets('real variant cart formatting preserves AMINAH baseline ${entry.key}', (t) async {
      final cart = CartProvider();
      final choice = VariantSaleChoice(scope: {'storeId': entry.key}, productId: 'p',
        variantId: 'v', name: 'Variante', unitPriceCents: 150000, availableQuantity: 1, epoch: 1);
      cart.addVariant(choice);
      await t.pumpWidget(ChangeNotifierProvider.value(value: cart, child: MaterialApp(
        home: Scaffold(body: VariantCartLineWidget(line: cart.variantItems.single)))));
      expect(find.textContaining(entry.value ? r'R$ 1.500,00' : r'R$ 1500.00'), findsOneWidget);
      expect(cart.variantItems.single.subtotalCents, 150000);
      await t.pumpWidget(const SizedBox.shrink()); cart.dispose();
    });
  }
}
