// Read-only synthetic Firestore and printing plugin boundary, never a real printer.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:store_connect/models/sale_order_model.dart';
import 'package:store_connect/services/pdf_receipt_service.dart';
import 'support/sales_characterization_firestore.dart';
import 'pilot_web_checkout_test.dart' show DemoCore;
import '../tool/validar_cupom_canonico.dart' as canonical;

const channel = MethodChannel('net.nfet.printing');
const codec = StandardMethodCodec();
Future<dynamic> pluginCallback(String method, Map<String, dynamic> args) {
  final completed = Completer<dynamic>();
  ServicesBinding.instance.channelBuffers.push(channel.name,
    codec.encodeMethodCall(MethodCall(method, args)), (ByteData? reply) {
      try { completed.complete(codec.decodeEnvelope(reply!)); }
      catch (error, trace) { completed.completeError(error, trace); }
    });
  return completed.future;
}
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SalesCharacterizationFirestore database;
  setUpAll(() async {
    TestFirebaseCoreHostApi.setUp(DemoCore()); await Firebase.initializeApp();
    database = SalesCharacterizationFirestore(); FirebaseFirestorePlatform.instance = database;
  });
  for (final plan in ['pro', 'business']) {
    for (final route in ['a4', 'thermal', 'share']) {
      testWidgets('Android $plan $route uses the existing canonical Web renderer', (tester) async {
        final originalPlatform = debugDefaultTargetPlatformOverride;
        final messenger = tester.binding.defaultBinaryMessenger;
        expect(messenger.checkMockMessageHandler(channel.name, null), isTrue,
          reason: 'Do not overwrite an unknown pre-existing printing mock.');
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
        database.docs.clear(); database.commits.clear(); database.reads.clear();
        database.docs['stores/isolated-hml-receipt'] = canonical.store(plan);
        database.docs['stores/isolated-hml-receipt/sales/synthetic-receipt-1'] = canonical.sale();
        var calls = 0; Uint8List? rendered; String? jobName;
        final originalStore = jsonEncode(database.docs['stores/isolated-hml-receipt']);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
          calls++;
          final args = Map<String, dynamic>.from(call.arguments as Map);
          jobName = args['name'] as String?;
          if (call.method == 'printPdf') {
            rendered = await pluginCallback('onLayout', args) as Uint8List;
            await pluginCallback('onCompleted', {'job': args['job'], 'completed': true});
            return 1;
          }
          if (call.method == 'sharePdf') { rendered = args['doc'] as Uint8List; return 1; }
          throw StateError('Unexpected printing call: ${call.method}');
        });
        await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('Synthetic receipt context'))));
        final order = SaleOrder(id: 'synthetic-receipt-1', totalAmount: 90, products: [], createdAt: DateTime.utc(2026),
          isPaid: true, paymentMethod: 'Misto', notes: '', storeId: 'isolated-hml-receipt',
          totalPaidAmount: 90, installmentCount: 0, installments: []);
        final service = PdfReceiptService();
        await tester.runAsync(() async {
          if (route == 'a4') { await service.viewAndSavePdf(order); }
          else if (route == 'thermal') { await service.viewThermalPdf(order); }
          else { await service.sharePdf(order, tester.element(find.byType(Scaffold))); }
        });
        expect(calls, 1); expect(rendered, isNotNull);
        expect(latin1.decode(rendered!.sublist(0, 8)), startsWith('%PDF-'));
        final widths = canonical.widths(rendered!);
        final expected = route == 'thermal' ? 80 * PdfPageFormat.mm : PdfPageFormat.a4.width;
        expect(widths, isNotEmpty); expect(widths.every((width) => (width - expected).abs() < 0.05), true);
        if (route != 'share') { expect(jobName, contains('LOJA HML SINTETICA')); }
        expect(database.commits, isEmpty);
        expect(jsonEncode(database.docs['stores/isolated-hml-receipt']), originalStore);
        expect(database.reads, contains('stores/isolated-hml-receipt/sales/synthetic-receipt-1'));
        } finally {
          try {
            messenger.setMockMethodCallHandler(channel, null);
          } finally {
            debugDefaultTargetPlatformOverride = originalPlatform;
          }
        }
      });
    }
  }
}
