import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/services/f11_catalog_source.dart';
import 'package:store_connect/services/product_code_lookup.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/widgets/product_code_entry.dart';
import 'product_label_document_test.dart' show scope, simple, variant;

class FakeCatalog extends CodCatalogPort {
  @override
  LabelScope scope = const LabelScope(
    'store-connect-hml',
    'operator-hml',
    'store-hml',
  );
  @override
  late final index = ProductCodeLookup(scope);
  @override
  int initialDocuments = 3;
  int reads = 0, checks = 0;
  bool closed = false;
  Completer<void>? pause;
  FakeCatalog() {
    index.replace(
      sourceScope: scope,
      rows: [
        const CodCandidate(productId: 'coffee', cod: '000123'),
        const CodCandidate(
          productId: 'shirt',
          variantId: 'blue-p',
          cod: 'CA_001_AZ_P',
        ),
      ],
      complete: true,
      fromServer: true,
      pendingWrites: false,
    );
  }
  @override
  Future<LabelScope> checkScope() async {
    checks++;
    return scope;
  }

  @override
  Future<Map<String, dynamic>> readCurrent(CodCandidate c) async {
    reads++;
    await pause?.future;
    return c.variantId == null ? simple() : variant();
  }

  @override
  Future<void> close() async {
    closed = true;
    index.invalidate();
    dispose();
  }
}

void main() {
  testWidgets('real COD adapter refuses before querying or selecting an item', (
    tester,
  ) async {
    final cart = CartProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: cart,
        child: MaterialApp(
          home: Scaffold(body: ProductCodeEntry(storeId: 'hml-only')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('f11-cod-error')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('f11-cod-entry')))
          .enabled,
      false,
    );
    expect(cart.itemCount, 0);
    final adapter = File(
      'lib/services/f11_catalog_source.dart',
    ).readAsStringSync();
    expect(adapter.contains('cloud_firestore'), false);
    expect(adapter.contains('.snapshots('), false);
  });
  testWidgets(
    'HID Enter uses existing simple and exact quoted variant cart; no per-key read',
    (tester) async {
      final source = FakeCatalog(), cart = CartProvider();
      var opens = 0, quotes = 0;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: cart,
          child: MaterialApp(
            home: Scaffold(
              body: ProductCodeEntry(
                storeId: scope.storeId,
                sourceFactory: (_) async {
                  opens++;
                  return source;
                },
                quote: (c, s) async {
                  quotes++;
                  expect(c.variantId, 'blue-p');
                  return VariantSaleChoice(
                    scope: {
                      'projectId': s.projectId,
                      'uid': s.uid,
                      'storeId': s.storeId,
                    },
                    productId: c.productId,
                    variantId: c.variantId!,
                    name: 'Azul P',
                    unitPriceCents: 1250,
                    availableQuantity: 3,
                    epoch: 3,
                    saleSchemaVersion: 5,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('f11-cod-entry'));
      await tester.enterText(field, '000123');
      expect(source.reads, 0);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(cart.simpleItems['coffee']!.quantity, 1);
      expect(cart.simpleItems['coffee']!.price, 10);
      expect(source.reads, 1);
      await tester.enterText(field, 'ca_001_az_p');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(cart.variantItems.single.choice.variantId, 'blue-p');
      expect(cart.variantItems.single.choice.unitPriceCents, 1250);
      expect(cart.totalAmount, 22.5);
      expect(opens, 1);
      expect(quotes, 1);
      expect(source.reads, 2);
      await tester.enterText(field, 'OLD_001');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(cart.itemCount, 2);
      expect(source.reads, 2);
      expect(find.byKey(const ValueKey('f11-cod-error')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(source.closed, true);
    },
  );
  testWidgets(
    'catalog update or session change during await prevents insertion',
    (tester) async {
      final source = FakeCatalog()..pause = Completer<void>(),
          cart = CartProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: cart,
          child: MaterialApp(
            home: Scaffold(
              body: ProductCodeEntry(
                storeId: scope.storeId,
                sourceFactory: (_) async => source,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '000123');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      source.index.invalidate();
      source.scope = const LabelScope('store-connect-hml', 'other', 'other');
      source.pause!.complete();
      await tester.pumpAndSettle();
      expect(cart.itemCount, 0);
      expect(find.byKey(const ValueKey('f11-cod-error')), findsOneWidget);
    },
  );
  test(
    'label generation/readers have no commercial writer or recovery dependencies; name search unchanged',
    () {
      for (final file in [
        'lib/services/product_label_data.dart',
        'lib/services/product_label_document.dart',
        'lib/services/product_label_access.dart',
        'lib/widgets/product_label_dialog.dart',
      ]) {
        final text = File(file).readAsStringSync();
        for (final forbidden in [
          'sale_mutation_store',
          'CartProvider',
          'confirmVariantSale',
          'prepare(',
          'recover(',
          'acknowledge(',
          'compareAndSet(',
          '.update(',
          '.set(',
        ]) {
          expect(text.contains(forbidden), false, reason: '$file: $forbidden');
        }
      }
      final sale = File(
        'lib/screens/sales/new_sale_screen.dart',
      ).readAsStringSync();
      expect(sale.contains("hintText: 'Pesquisar produtos...'"), true);
      expect(sale.contains('controller: _searchController'), true);
      expect(sale.contains('child: ProductCodeEntry'), true);
    },
  );
}
