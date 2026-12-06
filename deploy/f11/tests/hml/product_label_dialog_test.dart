import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/product_label_access.dart';
import 'package:store_connect/widgets/product_label_dialog.dart';
import 'product_label_document_test.dart' show simpleLabel;

void main() {
  testWidgets(
    'preview, print and export reuse frozen bytes; no commercial service or plugin invoked',
    (tester) async {
      Uint8List? preview, printed, exported;
      var verifications = 0, loads = 0, outputs = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductLabelDialog(
              load: () async {
                loads++;
                return ProductLabelBundle(simpleLabel(), () async {
                  verifications++;
                });
              },
              preview: (b) {
                preview = b;
                return const Text('Synthetic preview');
              },
              printDocument: (b, o) async {
                printed = b;
                outputs++;
              },
              exportDocument: (b, o) async {
                exported = b;
                outputs++;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Synthetic preview'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('label-print')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('label-export')));
      await tester.pumpAndSettle();
      expect(identical(preview, printed), true);
      expect(identical(printed, exported), true);
      expect(verifications, 2);
      expect(loads, 1);
      expect(outputs, 2);
      await tester.enterText(
        find.byKey(const ValueKey('label-quantity')),
        '101',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('label-error')), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('label-print')))
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets(
    'changed price/session blocks output and requires explicit refresh',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductLabelDialog(
              load: () async => ProductLabelBundle(simpleLabel(), () async {
                throw const FormatException(
                  'Cadastro ou preço mudou. Atualize a prévia.',
                );
              }),
              preview: (_) => const SizedBox(),
              printDocument: (_, __) async {
                calls++;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('label-print')));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(
        find.text('Cadastro ou preço mudou. Atualize a prévia.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('label-print')))
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets('small screen scroll-safe preview and malformed quantity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProductLabelDialog(
            load: () async => ProductLabelBundle(simpleLabel(), () async {}),
            preview: (_) => const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byKey(const ValueKey('label-quantity')), '1.5');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('label-error')), findsOneWidget);
  });
}
