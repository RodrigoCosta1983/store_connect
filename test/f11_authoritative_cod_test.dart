import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/f11_catalog_source.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/widgets/product_code_entry.dart';

const scope = LabelScope('store-connect-hml', 'operator', 'hml-store');
Map<String, dynamic> reply(String cod, {String? variant}) => {
  'status': 'available',
  'scope': {
    'projectId': scope.projectId,
    'uid': scope.uid,
    'storeId': scope.storeId,
  },
  'cod': cod,
  'identity': {
    'productId': variant == null ? 'simple' : 'shirt',
    'variantId': variant,
  },
  if (variant == null)
    'product': {
      'name': 'Café HML',
      'cod': cod,
      'price': 12.5,
      'quantidade': 3,
      'isArchived': false,
      'productKind': 'simple',
    },
};
void main() {
  test(
    'authoritative point selection, exact zero-preserving request and no catalogue cache reuse',
    () async {
      var calls = 0;
      final source = F11CatalogSource.forTesting(scope, (payload) async {
        calls++;
        expect(payload['cod'], '000123');
        expect(payload['scope'], {
          'projectId': scope.projectId,
          'uid': scope.uid,
          'storeId': scope.storeId,
        });
        return reply(payload['cod'] as String);
      }, () async => scope);
      expect(source.initialDocuments, 0);
      expect(calls, 0);
      final c = await source.resolve(' 000123 ');
      expect(c.productId, 'simple');
      expect((await source.readCurrent(c))['price'], 12.5);
      await source.resolve('000123');
      expect(calls, 2);
      await expectLater(source.resolve(''), throwsFormatException);
      expect(source.index.ready, false);
      expect(calls, 2);
      await source.close();
    },
  );
  test(
    'negative/historical/duplicate/incomplete/foreign responses never become selectable',
    () async {
      for (final bad in [
        {...reply('AA'), 'status': 'not-found'},
        {...reply('AA'), 'status': 'historical'},
        {...reply('AA'), 'status': 'blocked', 'reason': 'collision'},
        {...reply('AA'), 'status': 'unverified'},
        {
          ...reply('AA'),
          'scope': {
            'projectId': 'store-connect-app',
            'uid': scope.uid,
            'storeId': scope.storeId,
          },
        },
        {...reply('AA'), 'product': null},
        {...reply('AA'), 'cod': 'OTHER'},
        {
          ...reply('AA'),
          'identity': {'productId': 'p/foreign', 'variantId': null},
        },
      ]) {
        final s = F11CatalogSource.forTesting(
          scope,
          (_) async => bad,
          () async => scope,
        );
        await expectLater(s.resolve('AA'), throwsFormatException);
        expect(s.index.ready, false);
        await s.close();
      }
    },
  );
  test(
    'session change, overlapping responses and close invalidate pending result',
    () async {
      final pending = Completer<Map<String, dynamic>>();
      var current = scope;
      final s = F11CatalogSource.forTesting(
        scope,
        (_) => pending.future,
        () async => current,
      );
      final f = s.resolve('AA');
      await Future<void>.delayed(Duration.zero);
      current = const LabelScope('store-connect-hml', 'other', 'other');
      pending.complete(reply('AA'));
      await expectLater(f, throwsFormatException);
      expect(s.index.ready, false);
      await s.close();
    },
  );
  testWidgets(
    'Enter/HID uses existing mixed cart; no reads per key; current quote price wins',
    (tester) async {
      final cart = CartProvider();
      var calls = 0, quotes = 0;
      final s = F11CatalogSource.forTesting(scope, (request) async {
        calls++;
        final code = request['cod'] as String;
        return reply(code, variant: code == 'V01' ? 'blue-p' : null);
      }, () async => scope);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: cart,
          child: MaterialApp(
            home: Scaffold(
              body: ProductCodeEntry(
                storeId: scope.storeId,
                sourceFactory: (_) async => s,
                quote: (c, sc) async {
                  quotes++;
                  expect(c.variantId, 'blue-p');
                  return VariantSaleChoice(
                    scope: {
                      'projectId': sc.projectId,
                      'uid': sc.uid,
                      'storeId': sc.storeId,
                    },
                    productId: c.productId,
                    variantId: c.variantId!,
                    name: 'Azul P',
                    unitPriceCents: 1800,
                    availableQuantity: 4,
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
      final field = find.byType(TextField);
      await tester.enterText(field, '000123');
      expect(calls, 0);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(cart.simpleItems['simple']!.quantity, 1);
      expect(cart.simpleItems['simple']!.price, 12.5);
      await tester.enterText(field, 'v01');
      expect(calls, 1);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(quotes, 1);
      expect(cart.variantItems.single.choice.variantId, 'blue-p');
      expect(cart.totalAmount, 30.5);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
  testWidgets(
    'duplicate response leaves cart unchanged and exposes friendly reason',
    (tester) async {
      final cart = CartProvider();
      final s = F11CatalogSource.forTesting(
        scope,
        (_) async => {
          ...reply('DUP'),
          'status': 'blocked',
          'reason': 'collision',
        },
        () async => scope,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: cart,
          child: MaterialApp(
            home: Scaffold(
              body: ProductCodeEntry(
                storeId: scope.storeId,
                sourceFactory: (_) async => s,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'DUP');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(cart.itemCount, 0);
      expect(
        find.text('COD duplicado. Nenhum item selecionado.'),
        findsOneWidget,
      );
    },
  );
}
