import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/product_label_document.dart';

const scope = LabelScope('store-connect-hml', 'operator-hml', 'store-hml');
Map<String, dynamic> simple({String cod = '000123', double price = 10}) => {
  'name': 'Café tradicional',
  'cod': cod,
  'price': price,
  'quantidade': 5,
  'isArchived': false,
};
Map<String, dynamic> parent() => {
  'name': 'Camiseta algodão',
  'cod': 'CA_001',
  'productKind': 'variantParent',
  'variantSchemaVersion': 1,
  'attributeDefinitions': [
    {
      'attributeId': 'cor',
      'label': 'Cor',
      'values': [
        {'valueId': 'azul', 'label': 'Azul'},
      ],
    },
    {
      'attributeId': 'tamanho',
      'label': 'Tamanho',
      'values': [
        {'valueId': 'p', 'label': 'P'},
      ],
    },
  ],
};
Map<String, dynamic> variant() => {
  'productId': 'shirt',
  'variantSchemaVersion': 1,
  'cod': 'CA_001_AZ_P',
  'quantidade': 3,
  'attributes': [
    {'attributeId': 'cor', 'valueId': 'azul'},
    {'attributeId': 'tamanho', 'valueId': 'p'},
  ],
};
ProductLabelData simpleLabel() => ProductLabelData.simple(
  scope: scope,
  productId: 'coffee',
  storeName: 'Loja HML',
  product: simple(),
);
ProductLabelData variantLabel({bool own = false}) => ProductLabelData.variant(
  scope: scope,
  productId: 'shirt',
  variantId: 'blue-p',
  storeName: 'Loja HML',
  parent: parent(),
  variant: variant(),
  parentCommercial: {'priceCents': 1000},
  variantCommercial: own
      ? {
          'priceCents': {'mode': 'override', 'value': 1250},
        }
      : {
          'priceCents': {'mode': 'inherit'},
        },
);
void main() {
  test(
    '100 copies generate exactly 100 fixed pages; variant archived/incomplete refuses',
    () async {
      final bytes = await ProductLabelDocument.generate(
        simpleLabel(),
        const ProductLabelOptions(quantity: 100),
      );
      expect(
        RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length,
        100,
      );
      for (final bad in [
        {...variant(), 'isArchived': true},
        {...variant(), 'productId': 'other'},
      ]) {
        expect(
          () => ProductLabelData.variant(
            scope: scope,
            productId: 'shirt',
            variantId: 'blue-p',
            storeName: 'HML',
            parent: parent(),
            variant: bad,
            parentCommercial: {'priceCents': 1000},
            variantCommercial: {},
          ),
          throwsFormatException,
        );
      }
    },
  );
  test('simple canonical COD, zero preservation and current BRL price', () {
    final d = simpleLabel();
    expect(d.cod, '000123');
    expect(d.priceCents, 1000);
    expect(labelCod(' ca_001 '), 'CA_001');
    expect(labelMoney(1250).replaceAll('\u00a0', ' '), 'R\$ 12,50');
  });
  test('canonical variant attributes; own and inherited prices', () {
    expect(variantLabel().attributes, 'Cor: Azul · Tamanho: P');
    expect(variantLabel().priceCents, 1000);
    expect(variantLabel(own: true).priceCents, 1250);
    expect(
      () => ProductLabelData.variant(
        scope: scope,
        productId: 'shirt',
        variantId: 'blue-p',
        storeName: 'HML',
        parent: parent(),
        variant: {...variant(), 'attributes': []},
        parentCommercial: {'priceCents': 1000},
        variantCommercial: {},
      ),
      throwsFormatException,
    );
  });
  test(
    'mandatory identity, COD, archived state, text and price are guarded',
    () {
      for (final value in [null, '', '   ', 'A\nB', 'é']) {
        expect(() => labelCod(value), throwsFormatException);
      }
      for (final value in [null, 0, -1, double.nan, double.infinity, 1.234]) {
        expect(() => labelPriceCents(value), throwsFormatException);
      }
      expect(
        () => ProductLabelData.simple(
          scope: scope,
          productId: 'coffee',
          storeName: 'HML',
          product: {...simple(), 'isArchived': true},
        ),
        throwsFormatException,
      );
      expect(
        () => ProductLabelData.simple(
          scope: const LabelScope('store-connect-app', 'u', 's'),
          productId: 'p',
          storeName: 'PROD',
          product: simple(),
        ),
        throwsFormatException,
      );
      expect(
        () => ProductLabelData(
          scope: scope,
          productId: 'p',
          storeName: 'HML',
          name: 'Produto 😀',
          cod: '01',
          priceCents: 100,
        ),
        throwsFormatException,
      );
    },
  );
  test('physical formats, bounds and long COD refuse shrink or truncation', () {
    expect(ProductLabelFormat.mm50x30.widthMm, 50);
    expect(ProductLabelFormat.mm40x30.widthMm, 40);
    for (final q in [0, -1, 101]) {
      expect(
        () => ProductLabelOptions(quantity: q).validate(),
        throwsFormatException,
      );
    }
    const ProductLabelOptions(quantity: 100).validate();
    final long = ProductLabelData(
      scope: scope,
      productId: 'p',
      storeName: 'HML',
      name: 'Produto',
      cod: 'ABCDEFGHIJKLMNOPQRST',
      priceCents: 100,
    );
    expect(
      () => ProductLabelDocument.validate(
        long,
        const ProductLabelOptions(
          identification: ProductLabelIdentification.code128,
        ),
      ),
      throwsFormatException,
    );
    expect(ProductLabelDocument.modules('000123'), greaterThan(0));
  });
  test(
    'actual pure PDF pages, accents, names, without price and demo artifacts',
    () async {
      final out = Platform.environment['F11_OUTPUT_DIR'];
      for (final f in ProductLabelFormat.values) {
        final d = f == ProductLabelFormat.mm50x30
            ? variantLabel()
            : simpleLabel();
        final bytes = await ProductLabelDocument.generate(
          d,
          ProductLabelOptions(format: f, quantity: 2),
        );
        final raw = latin1.decode(bytes);
        expect(raw.startsWith('%PDF-'), true);
        expect(RegExp(r'/Type\s*/Page\b').allMatches(raw).length, 2);
        if (out != null) {
          await Directory(out).create(recursive: true);
          await File(
            '${out}/f11-demo-${f.widthMm.toInt()}x30.pdf',
          ).writeAsBytes(bytes);
        }
        final noPrice = await ProductLabelDocument.generate(
          d,
          ProductLabelOptions(format: f, showPrice: false),
        );
        expect(noPrice.length, greaterThan(200));
      }
      final longName = ProductLabelData(
        scope: scope,
        productId: 'p',
        storeName: 'Estabelecimento HML de nome bastante longo para ensaio',
        name:
            'Café com acentuação e descrição muito longa para comprovar o tratamento da apresentação sem alterar o código',
        cod: '000123',
        priceCents: 999,
      );
      expect(
        await ProductLabelDocument.generate(
          longName,
          const ProductLabelOptions(),
        ),
        isNotEmpty,
      );
    },
  );
}
