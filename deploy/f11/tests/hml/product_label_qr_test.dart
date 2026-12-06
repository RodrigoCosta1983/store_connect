import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/services/product_label_access.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/product_label_document.dart';
import 'package:store_connect/services/product_code_scanner.dart';
import 'package:store_connect/widgets/product_label_dialog.dart';
import 'product_label_document_test.dart' as fixture;

const codes = [
  'ES-0001-U',
  'HM-2026-57-01',
  'HML-20261123-57-01',
  'CA_001_A_P',
  'CA_001_P_M',
  '000123',
  'ABCDEFGHIJKLMNOPQRST',
];
ProductLabelData label(String cod, {bool variant = false}) => variant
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
Future<void> chooseMode(
  WidgetTester tester,
  ProductLabelIdentification mode,
) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey('label-identification')),
  );
  await tester.tap(find.byKey(const ValueKey('label-identification')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(mode.title).last);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'all modes and four unchanged sizes: exact static payload, automatic priority, matrix and PDFs',
    () async {
      final dir = Directory(Platform.environment['F11_QR_OUTPUT']!);
      await dir.create(recursive: true);
      final rows = <Map<String, dynamic>>[];
      expect(ProductLabelFormat.values.map((f) => f.widthMm), [50, 40, 60, 70]);
      expect(ProductLabelDocument.modulePoints, 2 * 72 / 203);
      expect(ProductLabelDocument.qrModulePoints, 3 * 72 / 203);
      for (var i = 0; i < codes.length; i++)
        for (final format in ProductLabelFormat.values)
          for (final mode in ProductLabelIdentification.values) {
            final base = label(codes[i]),
                fits = ProductLabelDocument.compatibleFormats(
                  base.cod,
                ).contains(format);
            final options = ProductLabelOptions(
              format: format,
              identification: mode,
              quantity: 2,
            );
            if (mode == ProductLabelIdentification.code128 && !fits) {
              await expectLater(
                ProductLabelDocument.generate(base, options),
                throwsFormatException,
              );
              continue;
            }
            final resolved = ProductLabelDocument.resolvedIdentification(
              base,
              options,
            );
            expect(
              resolved,
              mode == ProductLabelIdentification.qrCode ||
                      mode == ProductLabelIdentification.automatic && !fits
                  ? ProductLabelIdentification.qrCode
                  : ProductLabelIdentification.code128,
            );
            for (final variant in [false, true])
              for (final price in [false, true]) {
                final data = label(codes[i], variant: variant),
                    opts = ProductLabelOptions(
                      format: format,
                      identification: mode,
                      quantity: 2,
                      showPrice: price,
                    );
                final name =
                    'qr-$i-${format.widthMm.toInt()}-${mode.name}-${variant ? 'variant' : 'simple'}-${price ? 'price' : 'no-price'}.pdf';
                await File(
                  '${dir.path}/$name',
                ).writeAsBytes(await ProductLabelDocument.generate(data, opts));
                expect(data.cod, codes[i]);
                rows.add({
                  'file': name,
                  'cod': codes[i],
                  'format': format.widthMm,
                  'height': 30,
                  'mode': mode.name,
                  'resolved': resolved.name,
                  'qrModules': ProductLabelDocument.qrModules(data.cod),
                  'qrSideMm':
                      ProductLabelDocument.qrSidePoints(data.cod) * 25.4 / 72,
                  'variant': variant,
                  'price': price,
                  'pages': 2,
                });
              }
          }
      await File(
        '${dir.parent.path}/matrix.json',
      ).writeAsString(jsonEncode(rows));
    },
  );
  test(
    'QR rejects external/invalid content; forty-character internal COD remains unchanged',
    () async {
      for (final raw in [
        'https://x.test',
        'javascript:alert(1)',
        'intent:scan',
        'mailto:x@y',
        'www.example.com',
        '//example.com',
        '{"cmd":"sell"}',
        '<script>',
      ]) {
        expect(() => labelQrCod(raw), throwsFormatException);
        await expectLater(
          ProductLabelDocument.generate(
            label(raw),
            const ProductLabelOptions(
              identification: ProductLabelIdentification.qrCode,
            ),
          ),
          throwsFormatException,
        );
      }
      for (final raw in ['', 'A\nB', List.filled(41, 'A').join(), 'ç'])
        expect(() => labelQrCod(raw), throwsFormatException);
      final cod = List.filled(40, 'A').join(), data = label(cod, variant: true);
      expect(
        ProductLabelDocument.qrFits(data, ProductLabelFormat.mm50x30),
        true,
      );
      expect(labelQrCod(' 000123 '), '000123');
      final dir = Platform.environment['F11_QR_OUTPUT']!;
      await File('$dir/qr-40-characters.pdf').writeAsBytes(
        await ProductLabelDocument.generate(data, const ProductLabelOptions()),
      );
    },
  );
  testWidgets(
    'real dialog defaults auto QR in 50x30; manual Code128 offers QR without changing media',
    (tester) async {
      tester.view.physicalSize = const Size(1365, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var outputs = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductLabelDialog(
              load: () async =>
                  ProductLabelBundle(label('HM-2026-57-01'), () async {}),
              preview: (_) => const Text('PDF preview ready'),
              exportDocument: (_, options) async {
                expect(options.quantity, 10);
                expect(options.format, ProductLabelFormat.mm50x30);
                expect(
                  options.identification,
                  ProductLabelIdentification.qrCode,
                );
                outputs++;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Identificação utilizada: QR Code'), findsOneWidget);
      expect(find.byKey(const ValueKey('label-use-suggested')), findsNothing);
      expect(
        tester
            .widget<DropdownButton<ProductLabelFormat>>(
              find.byKey(const ValueKey('label-format')),
            )
            .value,
        ProductLabelFormat.mm50x30,
      );
      await chooseMode(tester, ProductLabelIdentification.code128);
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('label-export')))
            .onPressed,
        isNull,
      );
      expect(find.byKey(const ValueKey('label-use-suggested')), findsOneWidget);
      expect(find.text('Usar QR Code em 50 × 30 mm'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('label-use-qr')));
      await tester.tap(find.byKey(const ValueKey('label-use-qr')));
      await tester.pumpAndSettle();
      expect(find.text('Identificação utilizada: QR Code'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('label-quantity')));
      await tester.enterText(
        find.byKey(const ValueKey('label-quantity')),
        '10',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('label-export')));
      await tester.pumpAndSettle();
      expect(outputs, 1);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'short COD prefers Code128; explicit QR, no price and small screen remain safe',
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
                label('000123', variant: true),
                () async {},
              ),
              preview: (_) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Identificação utilizada: Código de barras — Code 128'),
        findsOneWidget,
      );
      await chooseMode(tester, ProductLabelIdentification.qrCode);
      expect(find.text('Identificação utilizada: QR Code'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'same native channel accepts two textual formats, rejects links and never applies invalid scans',
    () async {
      AppConfiguration.configure(AppEnvironment.hml);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        for (final code in codes) {
          String? applied;
          final scanner = ProductCodeScanner(read: () async => code);
          final result = await scanner.scan(
            currentScope: () => 'hml/user/store',
            apply: (v) => applied = v,
          );
          expect(result.status, CodeScanStatus.success);
          expect(applied, code);
          scanner.dispose();
        }
        for (final raw in [
          'https://x.test',
          'javascript:alert(1)',
          '{"cmd":"sell"}',
        ]) {
          var applied = false;
          final scanner = ProductCodeScanner(read: () async => raw);
          final result = await scanner.scan(
            currentScope: () => 'hml/user/store',
            apply: (_) => applied = true,
          );
          expect(result.status, CodeScanStatus.invalid);
          expect(applied, false);
          scanner.dispose();
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
