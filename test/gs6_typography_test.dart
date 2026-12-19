import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/product_label_document.dart';

void main() {
  test('50x30 accepts long names, variants and optional price for Code128 and QR', () async {
    const scope = LabelScope('store-connect-hml', 'test-user', 'test-store');
    for (final mode in [ProductLabelIdentification.code128, ProductLabelIdentification.qrCode]) {
      for (final price in [true, false]) {
        for (final variant in [true, false]) {
          final data = ProductLabelData(
            scope: scope,
            productId: 'test',
            variantId: variant ? 'variant' : null,
            storeName: 'Nome de loja suficientemente longo para avaliar limite visual',
            name: 'Produto com nome muito longo para testar limites da etiqueta',
            attributes: variant ? 'Cor azul tamanho grande' : '',
            cod: '123456',
            priceCents: 1234,
          );
          final pdf = await ProductLabelDocument.generate(data, ProductLabelOptions(
            format: ProductLabelFormat.mm50x30, identification: mode, showPrice: price,
          ));
          expect(pdf.length, greaterThan(500));
        }
      }
    }
    expect(ProductLabelDocument.marginMm, 1.3);
    expect(ProductLabelDocument.modulePoints, 2 * 72 / 203);
    expect(ProductLabelDocument.qrQuietModules, 4);
  });
}
