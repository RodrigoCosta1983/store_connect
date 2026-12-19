import 'package:store_connect/screens/printer_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:store_connect/services/product_label_access.dart';
import 'package:store_connect/widgets/product_label_dialog.dart';
import 'product_label_document_test.dart' show simpleLabel;
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/services/goldensky_hml_printer.dart';
import 'package:store_connect/services/product_label_data.dart';
import 'package:store_connect/services/product_label_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('store_connect/goldensky_hml');
  final scope = simpleLabel().scope;
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test('50x30 PDF preserves simple and variant data and batch pages', () async {
    final scope = LabelScope('store-connect-app', 'test-user', 'yeq1EoG6PNUseAEojwa8');
    for (final variant in [false, true]) {
      final data = ProductLabelData(
        scope: scope,
        productId: 'test-product',
        variantId: variant ? 'test-variant' : null,
        storeName: 'Loja teste',
        name: 'Produto teste',
        cod: '001',
        priceCents: 1290,
        attributes: variant ? 'Azul' : '',
      );
      for (final id in [
        ProductLabelIdentification.code128,
        ProductLabelIdentification.qrCode,
      ]) {
        final pdf = await ProductLabelDocument.generate(
          data,
          ProductLabelOptions(quantity: 3, identification: id),
        );
        final text = latin1.decode(pdf, allowInvalid: true);
        final boxes = RegExp(
          r'/MediaBox\s*\[\s*0\s+0\s+([\d.]+)\s+([\d.]+)\s*\]',
        ).allMatches(text);
        expect(boxes, isNotEmpty);
        for (final box in boxes) {
          expect(double.parse(box.group(1)!), closeTo(50 * 72 / 25.4, 0.2));
          expect(double.parse(box.group(2)!), closeTo(30 * 72 / 25.4, 0.2));
        }
        expect(RegExp(r'/Type\s*/Page\b').allMatches(text).length, 3);
      }
    }
  });
  test(
    'permission failure and uncertain send are propagated without retry',
    () async {
      expect(GoldenSkyHmlPrinter.available, isTrue);
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            if (call.method == 'devices')
              throw PlatformException(code: 'PERMISSION');
            if (call.method == 'send')
              throw PlatformException(code: 'SEND_UNCERTAIN');
            return null;
          });
      await expectLater(
        GoldenSkyHmlPrinter.devices(scope),
        throwsA(isA<PlatformException>()),
      );
      await expectLater(
        GoldenSkyHmlPrinter.send(scope, Uint8List.fromList([1, 2]), 2),
        throwsA(isA<PlatformException>()),
      );
      expect(calls, ['devices', 'send']);
    },
  );
  test('paired selection and one explicit batch send', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'devices')
            return [
              {'name': 'GoldenSky', 'address': 'test', 'selected': false},
            ];
          if (call.method == 'send') return {'status': 'sent', 'count': 3};
          return null;
        });
    expect(
      (await GoldenSkyHmlPrinter.devices(scope)).single['name'],
      'GoldenSky',
    );
    await GoldenSkyHmlPrinter.select(scope, 'test');
    await GoldenSkyHmlPrinter.send(scope, Uint8List.fromList([1]), 3);
    expect(calls.map((c) => c.method), ['devices', 'select', 'send']);
    expect((calls.last.arguments as Map)['count'], 3);
  });
  testWidgets('connection is explicit and gates send, including after loss', (
    tester,
  ) async {
    var status = 'disconnected';
    const firstAddress = '00:11:22:33:44:55';
    const secondAddress = '00:11:22:66:77:88';
    String? address;
    var alias = '';
    var failConnect = true;
    var conventional = 0;
    final calls = <String>[];
    final scopes = <String>{};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final arguments = call.arguments as Map;
      scopes.add(arguments['scope'] as String);
      switch (call.method) {
        case 'status':
          return {
            'state': status,
            'name': 'EY-260',
            'address': address,
            'alias': alias,
          };
        case 'devices':
          return [
            for (final device in [firstAddress, secondAddress])
              {
                'name': 'EY-260',
                'address': device,
                'selected': address == device,
              },
          ];
        case 'select':
          address = arguments['address'] as String;
        case 'configure':
          alias = arguments['alias'] as String;
        case 'connect':
          calls.add('connect');
          status = failConnect ? 'failed' : 'connected';
          if (failConnect) throw PlatformException(code: 'CONNECT');
        case 'disconnect':
          calls.add('disconnect');
          status = 'disconnected';
        case 'send':
          calls.add('send');
          throw PlatformException(code: 'SEND_UNCERTAIN');
      }
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PrinterSettingsScreen(verifyScope: () async => scope),
                    ),
                  ),
                  child: const Text('Configurar'),
                ),
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ProductLabelDialog(
                        load: () async =>
                            ProductLabelBundle(simpleLabel(), () async {}),
                        preview: (_) => const SizedBox(),
                        printDocument: (_, __) async {
                          conventional++;
                        },
                      ),
                    ),
                  ),
                  child: const Text('Etiqueta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> press(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final nativePrint = find.byKey(const ValueKey('label-goldensky'));
    final conventionalPrint = find.byKey(const ValueKey('label-print'));
    await press(find.text('Etiqueta'));
    expect(nativePrint, findsNothing);
    await press(conventionalPrint);
    expect(conventional, 1);
    await press(find.text('Fechar'));

    await press(find.text('Configurar'));
    expect(find.text('Impressoras e etiquetas'), findsOneWidget);
    await press(find.text('Selecionar impressora'));
    expect(find.text('EY-260 · $firstAddress'), findsOneWidget);
    await press(find.text('EY-260 · $secondAddress'));
    expect(address, secondAddress);
    final aliasField = find.byType(TextField);
    await tester.ensureVisible(aliasField);
    await tester.enterText(aliasField, 'Impressora do estoque');
    await press(find.text('Salvar preferências'));
    expect(alias, 'Impressora do estoque');
    final connect = find.text('Conectar impressora');
    await press(connect);
    expect(find.text('Falha de conexão'), findsOneWidget);
    failConnect = false;
    await press(connect);
    expect(find.text('Conectada'), findsOneWidget);
    await press(find.text('Desconectar impressora'));
    expect(calls.last, 'disconnect');
    await press(connect);
    expect(calls.where((method) => method == 'send'), isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await press(find.text('Etiqueta'));
    expect(find.text('Imprimir em Impressora do estoque'), findsOneWidget);
    await press(nativePrint);
    expect(find.text('Enviar 1 etiqueta de 50 × 30 mm?'), findsOneWidget);
    await press(find.text('Enviar'));
    expect(calls.where((method) => method == 'send'), hasLength(1));
    status = 'disconnected';
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(nativePrint, findsNothing);
    expect(connect, findsOneWidget);
    await press(conventionalPrint);
    expect(conventional, 2);
    expect(scopes, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
  testWidgets('configured Bluetooth test label requires manual confirmation', (
    tester,
  ) async {
    final sends = <Map<dynamic, dynamic>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'status') {
            return {
              'state': 'connected',
              'name': 'EY-260',
              'alias': 'Impressora do caixa',
              'address': '00:11:22:33:44:55',
              'method': 'bluetooth',
              'format': 'mm50x30',
            };
          }
          if (call.method == 'send') {
            sends.add(call.arguments as Map);
            return {'status': 'sent'};
          }
          return null;
        });

    await tester.pumpWidget(
      MaterialApp(home: PrinterSettingsScreen(verifyScope: () async => scope)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Impressora do caixa'), findsWidgets);
    Future<void> press(String caption) async {
      final finder = find.text(caption);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await press('Imprimir etiqueta de teste');
    expect(sends, isEmpty);
    await press('Cancelar');
    expect(sends, isEmpty);
    await press('Imprimir etiqueta de teste');
    await press('Imprimir teste');
    expect(sends, hasLength(1));
    expect(sends.single['count'], 1);
    expect(sends.single['pdf'], isA<Uint8List>());
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
