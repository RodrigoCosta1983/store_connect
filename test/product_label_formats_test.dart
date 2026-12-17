import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/product_label_access.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/product_label_document.dart';
import 'package:store_connect/widgets/product_label_dialog.dart';
import 'product_label_document_test.dart' as fixture;

const codes = [
  'ES-0001-U',
  'HM-2026-57-01',
  'HML-20261123-57-01',
  'CA_001_A_P',
  'CA_001_P_M',
  '000123',
];
ProductLabelData label(String cod, {bool isVariant = false}) => isVariant
    ? ProductLabelData.variant(
        scope: fixture.scope,
        productId: 'shirt',
        variantId: 'blue-p',
        storeName: 'Loja HML',
        parent: fixture.parent(),
        variant: {...fixture.variant(), 'cod': cod},
        parentCommercial: {'priceCents': 1000},
        variantCommercial: {
          'priceCents': {'mode': 'inherit'},
        },
      )
    : ProductLabelData.simple(
        scope: fixture.scope,
        productId: 'coffee',
        storeName: 'Loja HML',
        product: fixture.simple(cod: cod),
      );

Future<void> chooseLegacyBarcode(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey('label-identification')),
  );
  await tester.tap(find.byKey(const ValueKey('label-identification')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(ProductLabelIdentification.code128.title).last);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'six current CODs: unchanged legibility, exact matrix, compact numeric encoding and PDFs',
    () async {
      final rows = <Map<String, dynamic>>[],
          out = Directory(Platform.environment['F11_FORMAT_OUTPUT']!);
      await out.create(recursive: true);
      const expectedMinimumFormats = [50, 60, 70, 50, 50, 40];
      expect(ProductLabelDocument.modulePoints, 2 * 72 / 203);
      expect(ProductLabelDocument.marginMm, 1.3);
      expect(ProductLabelDocument.modules('000123'), 68);
      for (var i = 0; i < codes.length; i++) {
        final cod = codes[i],
            minimum = ProductLabelDocument.minimumWidthMm(cod),
            formats = ProductLabelDocument.compatibleFormats(cod);
        expect(formats.first.widthMm, expectedMinimumFormats[i], reason: cod);
        final files = <Map<String, dynamic>>[];
        for (final f in ProductLabelFormat.values) {
          if (!formats.contains(f)) {
            expect(
              () => ProductLabelDocument.validate(
                label(cod),
                ProductLabelOptions(
                  format: f,
                  identification: ProductLabelIdentification.code128,
                ),
              ),
              throwsFormatException,
            );
            continue;
          }
          expect(f.widthMm, greaterThanOrEqualTo(minimum));
          for (final isVariant in [false, true])
            for (final price in [false, true]) {
              final data = label(cod, isVariant: isVariant);
              expect(data.cod, cod);
              final name =
                  'cod-$i-${f.widthMm.toInt()}-${isVariant ? 'variant' : 'simple'}-${price ? 'price' : 'no-price'}.pdf';
              await File('${out.path}/$name').writeAsBytes(
                await ProductLabelDocument.generate(
                  data,
                  ProductLabelOptions(
                    format: f,
                    quantity: 2,
                    showPrice: price,
                    identification: ProductLabelIdentification.code128,
                  ),
                ),
              );
              files.add({
                'file': name,
                'widthMm': f.widthMm,
                'heightMm': 30,
                'pages': 2,
                'cod': cod,
                'variant': isVariant,
                'price': price,
              });
            }
        }
        rows.add({
          'cod': cod,
          'modules': ProductLabelDocument.modules(cod),
          'minimumWidthMm': minimum,
          'compatibleWidthsMm': formats.map((f) => f.widthMm).toList(),
          'suggestedWidthMm': formats.first.widthMm,
          'files': files,
        });
      }
      await File(
        '${out.parent.path}/compatibility.json',
      ).writeAsString(jsonEncode(rows));
    },
  );
  test(
    'none of the four formats fits: refuse every output without shortening COD',
    () async {
      const cod = 'ABCDEFGHIJKLMNOPQRST';
      final data = label(cod);
      expect(ProductLabelDocument.suggestedFormat(cod), isNull);
      expect(ProductLabelDocument.minimumWidthMm(cod), greaterThan(70));
      for (final f in ProductLabelFormat.values) {
        await expectLater(
          ProductLabelDocument.generate(
            data,
            ProductLabelOptions(
              format: f,
              identification: ProductLabelIdentification.code128,
            ),
          ),
          throwsFormatException,
        );
      }
      expect(data.cod, cod);
    },
  );
  testWidgets(
    'dialog offers smallest format, preserves choice, counts copies and refreshes preview',
    (tester) async {
      tester.view.physicalSize = const Size(1365, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var previews = 0, outputs = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductLabelDialog(
              load: () async =>
                  ProductLabelBundle(label('HM-2026-57-01'), () async {}),
              preview: (_) {
                previews++;
                return const Text('Actual PDF ready');
              },
              exportDocument: (_, o) async {
                expect(o.quantity, 10);
                expect(o.format, ProductLabelFormat.mm70x30);
                outputs++;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await chooseLegacyBarcode(tester);
      expect(find.textContaining('editor canônico'), findsNothing);
      expect(find.byKey(const ValueKey('label-use-suggested')), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('label-export')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('label-use-suggested')));
      await tester.pumpAndSettle();
      expect(find.text('Actual PDF ready'), findsOneWidget);
      expect(find.byKey(const ValueKey('label-use-suggested')), findsNothing);
      expect(
        tester
            .widget<DropdownButton<ProductLabelFormat>>(
              find.byKey(const ValueKey('label-format')),
            )
            .value,
        ProductLabelFormat.mm60x30,
      );
      await tester.tap(find.byKey(const ValueKey('label-format')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('70 × 30 mm').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('label-quantity')),
        '10',
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Serão geradas 10 etiquetas (10 páginas)'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<DropdownButton<ProductLabelFormat>>(
              find.byKey(const ValueKey('label-format')),
            )
            .value,
        ProductLabelFormat.mm70x30,
      );
      await tester.tap(find.byKey(const ValueKey('label-export')));
      await tester.pumpAndSettle();
      expect(outputs, 1);
      expect(previews, greaterThanOrEqualTo(3));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'small screen and code beyond 70 mm stay safe with manual count',
    (tester) async {
      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductLabelDialog(
              load: () async => ProductLabelBundle(
                label('ABCDEFGHIJKLMNOPQRST'),
                () async {},
              ),
              preview: (_) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await chooseLegacyBarcode(tester);
      expect(
        find.textContaining('Nenhum dos formatos disponíveis'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('label-use-suggested')), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('label-print')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('label-export')))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
