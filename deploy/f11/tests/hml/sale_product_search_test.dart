import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:store_connect/services/sale_product_search.dart';
import 'package:store_connect/services/variant_sale.dart';
import 'package:store_connect/services/variant_catalog_summary.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/widgets/variant_sale_widgets.dart';

Map<String, dynamic> parent(String name) => {
  'name': name,
  'productKind': 'variantParent',
  'attributeDefinitions': [
    {
      'attributeId': 'color',
      'label': 'Cor',
      'values': [
        {'valueId': 'blue', 'label': 'Azul'},
      ],
    },
  ],
};
Map<String, dynamic> variant(
  String product,
  String cod, {
  bool archived = false,
}) => {
  'productId': product,
  'variantSchemaVersion': 1,
  'cod': cod,
  'isArchived': archived,
  'attributes': [
    {'attributeId': 'color', 'valueId': 'blue'},
  ],
};

class ChoiceReader extends Fake implements VariantSaleAccess {
  int reads = 0;
  final chosen = VariantSaleChoice(
    scope: {'projectId': 'store-connect-hml', 'uid': 'u', 'storeId': 's'},
    productId: 'shirt',
    variantId: 'blue',
    name: 'Camiseta Azul',
    unitPriceCents: 1000,
    availableQuantity: 3,
    epoch: 1,
  );
  @override
  Future<Map<String, dynamic>> choices(String id) async {
    reads++;
    return {
      'source': 'server',
      'variants': [
        {
          'variantId': 'blue',
          'productId': 'shirt',
          'name': 'Camiseta Azul',
          'status': 'available',
          'unitPriceCents': 1000,
          'availableQuantity': 3,
        },
        {
          'variantId': 'other',
          'productId': 'shirt',
          'name': 'Outra variante',
          'status': 'available',
          'unitPriceCents': 2000,
          'availableQuantity': 5,
        },
      ],
    };
  }

  @override
  VariantSaleChoice choice(
    Map<String, dynamic> data,
    Map<String, dynamic> row,
  ) => chosen;
  @override
  Future<void> close() async {}
}

void main() {
  late SaleProductSearch search;
  late Map<String, StreamController<SaleVariantSearchPage>> streams;
  late int reads;
  void emit(
    String id,
    Map<String, Map<String, dynamic>> rows, {
    String store = 's',
    bool server = true,
    bool pending = false,
  }) => streams[id]!.add(
    SaleVariantSearchPage(
      storeId: store,
      productId: id,
      rows: rows,
      fromServer: server,
      pendingWrites: pending,
    ),
  );
  setUp(() {
    streams = {};
    reads = 0;
    search = SaleProductSearch(
      storeId: 's',
      reader: (id) {
        reads++;
        return (streams[id] ??= StreamController<SaleVariantSearchPage>())
            .stream;
      },
    );
  });
  tearDown(() async {
    search.dispose();
    for (final s in streams.values) {
      await s.close();
    }
  });
  test(
    'simple name and COD reuse manager matching without losing leading zeros',
    () {
      final simple = {'name': 'Café', 'cod': '000123'};
      expect(search.matches('coffee', simple, 'café'), true);
      expect(search.matches('coffee', simple, ' 000123 '), true);
      expect(search.matches('coffee', simple, '00124'), false);
      expect(
        search.matches('coffee', {
          'name': 'X',
          'cod': '001',
          'barcode': '789999',
        }, '789999'),
        false,
      );
    },
  );
  test('variant parent is found by name without selecting a variant', () {
    final p = parent('Camiseta');
    search.syncParents({'shirt': p}, confirmed: true);
    expect(search.matches('shirt', p, 'camiseta'), true);
    expect(search.selectionFilter('shirt', p, 'camiseta'), isEmpty);
  });
  test(
    'specific variant COD returns identity and attributes, preserving zeros',
    () async {
      final p = parent('Camiseta');
      search.syncParents({'shirt': p}, confirmed: true);
      emit('shirt', {'blue': variant('shirt', ' 000AZ_P ')});
      await Future<void>.delayed(Duration.zero);
      expect(search.matches('shirt', p, '000az_p'), true);
      final hit = search.selectionFilter('shirt', p, '000az_p');
      expect(hit.keys, ['blue']);
      expect(hit['blue'], contains('Cor: Azul'));
      expect(hit['blue'], contains('000AZ_P'));
    },
  );
  test('duplicate COD keeps all parents and all variant identities', () async {
    final a = parent('Camiseta'), b = parent('Outra');
    search.syncParents({'a': a, 'b': b}, confirmed: true);
    emit('a', {'one': variant('a', 'DUP'), 'two': variant('a', 'DUP')});
    emit('b', {'three': variant('b', 'DUP')});
    await Future<void>.delayed(Duration.zero);
    expect(search.variantLabels('a', 'DUP'), hasLength(2));
    expect(search.variantLabels('b', 'DUP'), hasLength(1));
    expect(search.matches('a', a, 'DUP'), true);
    expect(search.matches('b', b, 'DUP'), true);
  });
  test('typing and rebuilding do not restart remote readers', () async {
    final p = parent('Camiseta');
    search.syncParents({'shirt': p}, confirmed: true);
    emit('shirt', {'blue': variant('shirt', 'CA_001')});
    await Future<void>.delayed(Duration.zero);
    for (var i = 0; i < 100; i++) {
      search.syncParents({'shirt': p}, confirmed: true);
      search.matches('shirt', p, 'CA_$i');
    }
    expect(reads, 1);
  });
  test(
    'cache, pending writes, errors and initial load are explicitly partial',
    () async {
      search.syncParents({'shirt': parent('Camiseta')}, confirmed: true);
      expect(search.partial, true);
      emit('shirt', {}, server: false);
      await Future<void>.delayed(Duration.zero);
      expect(search.partial, true);
      emit('shirt', {}, pending: true);
      await Future<void>.delayed(Duration.zero);
      expect(search.partial, true);
      emit('shirt', {});
      await Future<void>.delayed(Duration.zero);
      expect(search.partial, false);
      streams['shirt']!.addError(StateError('unavailable'));
      await Future<void>.delayed(Duration.zero);
      expect(search.partial, true);
    },
  );
  test(
    'foreign store, foreign parent and archived variants do not match',
    () async {
      search.syncParents({'shirt': parent('Camiseta')}, confirmed: true);
      emit('shirt', {'blue': variant('shirt', 'COD')}, store: 'foreign');
      await Future<void>.delayed(Duration.zero);
      expect(search.variantLabels('shirt', 'COD'), isEmpty);
      expect(search.partial, true);
      emit('shirt', {
        'bad': variant('other', 'COD'),
        'old': variant('shirt', 'COD', archived: true),
      });
      await Future<void>.delayed(Duration.zero);
      expect(search.variantLabels('shirt', 'COD'), isEmpty);
    },
  );
  test('removal and invalidation clear cached identities', () async {
    search.syncParents({'shirt': parent('Camiseta')}, confirmed: true);
    emit('shirt', {'blue': variant('shirt', 'COD')});
    await Future<void>.delayed(Duration.zero);
    search.syncParents({}, confirmed: true);
    expect(search.variantLabels('shirt', 'COD'), isEmpty);
    search.invalidate();
    expect(search.partial, true);
    expect(
      search.matches('old', {'name': 'Old', 'isArchived': true}, 'old'),
      false,
    );
  });
  test(
    'updates replace old codes and never create a historical alias',
    () async {
      search.syncParents({'shirt': parent('Camiseta')}, confirmed: true);
      emit('shirt', {'blue': variant('shirt', 'OLD')});
      await Future<void>.delayed(Duration.zero);
      emit('shirt', {'blue': variant('shirt', 'NEW')});
      await Future<void>.delayed(Duration.zero);
      expect(search.variantLabels('shirt', 'OLD'), isEmpty);
      expect(search.variantLabels('shirt', 'NEW').keys, ['blue']);
    },
  );
  testWidgets(
    'search result opens existing selector; only explicit tap adds quoted variant',
    (tester) async {
      final access = ChoiceReader(), cart = CartProvider();
      var selections = 0;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: cart,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 450,
                child: VariantParentSaleCard(
                  storeId: 's',
                  productId: 'shirt',
                  name: 'Camiseta',
                  searchLabels: const {'blue': 'COD CA_001 · Azul · blue'},
                  summaryWatcher: (_, __) => Stream.value(
                    const VariantCatalogSummary(
                      quantity: 3,
                      minimumPriceCents: 1000,
                      maximumPriceCents: 1000,
                    ),
                  ),
                  factory: (_) async => access,
                  onSelected: (choice) {
                    selections++;
                    cart.addVariant(choice);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(cart.itemCount, 0);
      expect(selections, 0);
      await tester.tap(find.byKey(const ValueKey('select-variants-shirt')));
      await tester.pumpAndSettle();
      expect(access.reads, 1);
      expect(cart.itemCount, 0);
      expect(find.byKey(const ValueKey('choose-variant-other')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('choose-variant-blue')));
      await tester.pumpAndSettle();
      expect(selections, 1);
      expect(cart.variantItems.single.choice, same(access.chosen));
      expect(cart.totalAmount, 10);
    },
  );
}
