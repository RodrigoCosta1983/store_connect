import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/services/product_code_scanner.dart';
import 'package:store_connect/widgets/product_code_scan_button.dart';
import 'package:store_connect/providers/cart_provider.dart';
import 'package:store_connect/services/sale_product_search.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppConfiguration.configure(AppEnvironment.hml);
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ProductCodeScanner.channel, null);
  });
  test(
    'native contract returns only normalized COD with leading zeros',
    () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ProductCodeScanner.channel, (call) async {
            calls.add(call);
            return ' 000az_p ';
          });
      final scanner = ProductCodeScanner();
      String? applied;
      final result = await scanner.scan(
        currentScope: () => 'hml/u/s',
        apply: (v) => applied = v,
      );
      expect(result.status, CodeScanStatus.success);
      expect(applied, '000AZ_P');
      expect(calls.single.method, 'scanCode128');
      expect(calls.single.arguments, isNull);
      scanner.dispose();
    },
  );
  test('cancel leaves search unchanged', () async {
    final scanner = ProductCodeScanner(read: () async => null);
    var value = 'old';
    expect(
      (await scanner.scan(
        currentScope: () => 's',
        apply: (v) => value = v,
      )).status,
      CodeScanStatus.cancelled,
    );
    expect(value, 'old');
    scanner.dispose();
  });
  test(
    'invalid, non-text and control codes never replace the search',
    () async {
      for (final raw in <Object>[
        '',
        '   ',
        '\u0000bad',
        List.filled(41, 'A').join(),
        {'image': 'not accepted'},
      ]) {
        final scanner = ProductCodeScanner(read: () async => raw);
        var applied = false;
        expect(
          (await scanner.scan(
            currentScope: () => 's',
            apply: (_) => applied = true,
          )).status,
          CodeScanStatus.invalid,
        );
        expect(applied, false);
        scanner.dispose();
      }
    },
  );
  test(
    'Google services, missing module, permission and generic failure remain manual',
    () async {
      final errors = {
        'PLAY_SERVICES_UNAVAILABLE': CodeScanStatus.playServices,
        'SCANNER_UNAVAILABLE': CodeScanStatus.unavailable,
        'CAMERA_PERMISSION': CodeScanStatus.permission,
        'SCAN_FAILED': CodeScanStatus.failed,
      };
      for (final entry in errors.entries) {
        final scanner = ProductCodeScanner(
          read: () async => throw PlatformException(code: entry.key),
        );
        final result = await scanner.scan(
          currentScope: () => 's',
          apply: (_) => fail('Should not fill'),
        );
        expect(result.status, entry.value);
        expect(result.message, contains('pesquisa manual'));
        scanner.dispose();
      }
    },
  );
  test(
    'simultaneous requests are blocked and sequential repeats are harmless',
    () async {
      final pending = Completer<Object?>();
      var reads = 0, applies = 0;
      final scanner = ProductCodeScanner(
        read: () {
          reads++;
          return pending.future;
        },
      );
      final first = scanner.scan(
        currentScope: () => 's',
        apply: (_) => applies++,
      );
      expect(
        (await scanner.scan(
          currentScope: () => 's',
          apply: (_) => applies++,
        )).status,
        CodeScanStatus.busy,
      );
      expect(reads, 1);
      pending.complete('000123');
      await first;
      expect(
        (await scanner.scan(
          currentScope: () => 's',
          apply: (_) => applies++,
        )).status,
        CodeScanStatus.success,
      );
      expect(reads, 2);
      expect(applies, 2);
      scanner.dispose();
    },
  );
  test('session or store change rejects the late result', () async {
    final pending = Completer<Object?>();
    var scope = 'u1/store1', applied = false;
    final scanner = ProductCodeScanner(read: () => pending.future);
    final future = scanner.scan(
      currentScope: () => scope,
      apply: (_) => applied = true,
    );
    scope = 'u2/store2';
    pending.complete('COD');
    expect((await future).status, CodeScanStatus.sessionChanged);
    expect(applied, false);
    scanner.dispose();
  });
  test('leaving the screen ignores the late native callback', () async {
    final pending = Completer<Object?>(),
        scanner = ProductCodeScanner(read: () => pending.future);
    var applied = false;
    final future = scanner.scan(
      currentScope: () => 's',
      apply: (_) => applied = true,
    );
    scanner.dispose();
    pending.complete('COD');
    expect((await future).status, CodeScanStatus.sessionChanged);
    expect(applied, false);
  });
  test(
    'unknown scope and unsupported platforms do not launch scanner',
    () async {
      var calls = 0;
      final scanner = ProductCodeScanner(
        read: () async {
          calls++;
          return 'COD';
        },
      );
      expect(
        (await scanner.scan(
          currentScope: () => null,
          apply: (_) => fail('No scope'),
        )).status,
        CodeScanStatus.sessionChanged,
      );
      expect(
        productCodeScannerAvailable(
          projectId: 'store-connect-app',
          web: false,
          platform: TargetPlatform.android,
        ),
        false,
      );
      expect(
        productCodeScannerAvailable(
          projectId: 'store-connect-hml',
          web: true,
          platform: TargetPlatform.android,
        ),
        false,
      );
      expect(
        productCodeScannerAvailable(
          projectId: 'store-connect-hml',
          web: false,
          platform: TargetPlatform.iOS,
        ),
        false,
      );
      expect(calls, 0);
      scanner.dispose();
    },
  );
  testWidgets(
    'button fills the actual text controller and query without touching cart',
    (tester) async {
      final controller = TextEditingController(text: 'old'),
          cart = CartProvider();
      var query = 'old';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            ProductCodeScanner.channel,
            (_) async => '000123',
          );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(
              controller: controller,
              decoration: InputDecoration(
                suffixIcon: productCodeScanAction(
                  currentScope: () => 'u/s',
                  onCode: (code) =>
                      fillCodSearch(controller, code, (v) => query = v),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('scan-product-cod')));
      await tester.pumpAndSettle();
      expect(controller.text, '000123');
      expect(query, '000123');
      expect(controller.selection.baseOffset, 6);
      expect(cart.itemCount, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      cart.dispose();
      debugDefaultTargetPlatformOverride = null;
    },
  );
  testWidgets('manual edits while scanner is open are preserved', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'before'),
        pending = Completer<Object?>();
    var query = 'before';
    final scanner = ProductCodeScanner(read: () => pending.future);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(
            controller: controller,
            decoration: InputDecoration(
              suffixIcon: productCodeScanAction(
                scanner: scanner,
                currentScope: () => 'u/s/${controller.text}',
                onCode: (code) =>
                    fillCodSearch(controller, code, (v) => query = v),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('scan-product-cod')));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'manual');
    query = 'manual';
    pending.complete('000123');
    await tester.pumpAndSettle();
    expect(controller.text, 'manual');
    expect(query, 'manual');
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    debugDefaultTargetPlatformOverride = null;
  });
  testWidgets('button is absent on non-Android platform', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(
            decoration: InputDecoration(
              suffixIcon: productCodeScanAction(
                currentScope: () => 's',
                onCode: (_) => fail('Not Android'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('scan-product-cod')), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
  test(
    'search variant readers cancel on parent removal and on disposal',
    () async {
      var starts = 0, cancels = 0;
      final streams = <StreamController<SaleVariantSearchPage>>[];
      final search = SaleProductSearch(
        storeId: 's',
        reader: (id) {
          starts++;
          final stream = StreamController<SaleVariantSearchPage>(
            onCancel: () => cancels++,
          );
          streams.add(stream);
          return stream.stream;
        },
      );
      final products = {
        'p': <String, dynamic>{'name': 'P', 'productKind': 'variantParent'},
      };
      search.syncParents(products, confirmed: true);
      for (var i = 0; i < 50; i++) {
        search.syncParents(products, confirmed: true);
        search.matches('p', products['p']!, 'COD');
      }
      expect(starts, 1);
      search.syncParents({}, confirmed: true);
      await Future<void>.delayed(Duration.zero);
      expect(cancels, 1);
      search.syncParents(products, confirmed: true);
      expect(starts, 2);
      search.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(cancels, 2);
      for (final stream in streams) {
        await stream.close();
      }
    },
  );
}
