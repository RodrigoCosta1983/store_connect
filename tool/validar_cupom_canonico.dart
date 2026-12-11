import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:store_connect/services/sale_receipt_document.dart';

void check(bool value, String message) { if (!value) { throw StateError(message); } }
Map<String, dynamic> store(String plan) => {
  'name': 'LOJA HML SINTETICA', 'subscriptionType': plan, 'subscriptionStatus': 'active',
  'phone': '(00) 0000-0000', 'whatsapp': '(00) 00000-0000',
  'perfilFiscal': {'razaoSocial': 'EMPRESA SINTETICA LTDA', 'nomeFantasia': 'Loja HML',
    'cnpj': '12345678000199', 'inscricaoEstadual': 'ISENTA', 'logradouro': 'Rua de teste',
    'numero': '123', 'complemento': 'Sala HML', 'bairro': 'Centro de teste',
    'municipio': 'Cidade de teste', 'uf': 'RJ', 'cep': '00000000',
    'focus': {'syntheticOnlySentinel': 'NEVER_RENDER_OR_READ_A_REAL_SECRET'}}};
Map<String, dynamic> sale() => {
  'storeId': 'isolated-hml-receipt', 'totalAmount': 90.0, 'totalPaidAmount': 90.0,
  'isPaid': true, 'paymentMethod': 'Misto', 'notes': 'Desconto ja incorporado ao preco registrado',
  'products': [{'productId': 'p', 'name': 'Produto sintetico', 'quantity': 2, 'price': 45.0}],
  'payments': [{'method': 'Dinheiro', 'amountCents': 4000}, {'method': 'PIX', 'amountCents': 5000}],
};
SaleReceiptData data(Map<String, dynamic> shop, Map<String, dynamic> original) =>
  SaleReceiptData.fromRecords(saleId: 'synthetic-receipt-1', store: shop,
    sale: original, saleDate: DateTime.utc(2026, 11, 29, 15));
List<double> widths(Uint8List bytes) => RegExp(r'/MediaBox\s*\[\s*0(?:\.0+)?\s+0(?:\.0+)?\s+([0-9.]+)\s+[0-9.]+\s*\]')
  .allMatches(latin1.decode(bytes)).map((m) => double.parse(m[1]!)).toList();

Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) { throw ArgumentError('One local artifact output directory required'); }
  final out = Directory(arguments.single); await out.create(recursive: true);
  final results = <Map<String, Object>>[];
  Future<void> run(String name, Future<void> Function() action) async {
    try { await action(); results.add({'name': name, 'status': 'PASS'}); }
    catch (error) {
      results.add({'name': name, 'status': 'FAIL', 'error': error.toString()});
      await File('${out.path}/RESULTADO_CUPOM_DART.json').writeAsString(jsonEncode({'status': 'STOPPED_NO_RETRY', 'checks': results}));
      rethrow;
    }
  }
  for (final plan in ['pro', 'business']) {
    await run('$plan uses the same canonical identification fields without fiscal activation', () async {
      final originalStore = store(plan), originalSale = sale();
      final frozen = jsonEncode([originalStore, originalSale]);
      final receipt = data(originalStore, originalSale);
      check(receipt.storeName == 'LOJA HML SINTETICA', 'Canonical store name missing');
      check(receipt.legalName == 'EMPRESA SINTETICA LTDA', 'Canonical legal name missing');
      check(receipt.cnpj == '12.345.678/0001-99', 'Canonical CNPJ missing');
      check(receipt.ie == 'ISENTA' && receipt.address.join(' ').contains('Rua de teste'), 'Address/IE missing');
      check(receipt.phone.isNotEmpty && receipt.whatsapp.isNotEmpty, 'Existing contact missing');
      check(jsonEncode([originalStore, originalSale]) == frozen, 'Original records were mutated');
    });
  }
  await run('mixed payments and saved discounted totals are preserved without recalculation', () async {
    final receipt = data(store('pro'), sale());
    check(receipt.totalCents == 9000 && receipt.receivedCents == 9000 && receipt.outstandingCents == 0, 'Original financial totals changed');
    check(receipt.payments.length == 2 && receipt.payments[0].amountCents == 4000 && receipt.payments[1].amountCents == 5000, 'Payment breakdown changed');
    check(receipt.items.single.quantity == 2 && receipt.items.single.unitCents == 4500 && receipt.items.single.totalCents == 9000, 'Original item values changed');
  });
  await run('legacy canonical fallbacks do not invent missing tax identification', () async {
    final receipt = data({'name': 'Legacy HML', 'document': '12345678000199', 'endereco': 'Endereco existente'}, sale());
    check(receipt.cnpj == '12.345.678/0001-99' && receipt.address.single == 'Endereco existente', 'Existing fallback changed');
    final missing = data({'name': 'Sem cadastro fiscal', 'document': 'invalid'}, sale());
    check(missing.cnpj.isEmpty && missing.legalName.isEmpty, 'Missing fields were invented');
  });
  for (final mm in [58, 80]) {
    await run('existing PDF renderer generates an actual ${mm}mm receipt', () async {
      final bytes = await SaleReceiptDocument.generate(data(store('pro'), sale()), thermalWidthMm: mm.toDouble());
      check(latin1.decode(bytes.sublist(0, 8)).startsWith('%PDF-'), 'Invalid PDF header');
      final boxes = widths(bytes); check(boxes.isNotEmpty, 'No PDF page dimensions found');
      check(boxes.every((width) => (width - mm * PdfPageFormat.mm).abs() < 0.05), 'Thermal width changed');
      await File('${out.path}/CUPOM_HML_SINTETICO_${mm}mm.pdf').writeAsBytes(bytes, flush: true);
    });
  }
  await run('existing A4 renderer remains available', () async {
    final bytes = await SaleReceiptDocument.generate(data(store('business'), sale()), pageFormat: PdfPageFormat.a4);
    final boxes = widths(bytes); check(boxes.isNotEmpty, 'No A4 page dimensions');
    check(boxes.every((width) => (width - PdfPageFormat.a4.width).abs() < 0.05), 'A4 width changed');
    await File('${out.path}/CUPOM_HML_SINTETICO_A4.pdf').writeAsBytes(bytes, flush: true);
  });
  final result = {'status': 'PASS_MODEL_AND_PDF_ONLY', 'executed': results.length, 'passed': results.length,
    'failed': 0, 'checks': results, 'physicalPrinterValidated': false, 'androidPluginValidated': false,
    'commercialOperations': 0, 'remoteMutations': 0};
  await File('${out.path}/RESULTADO_CUPOM_DART.json').writeAsString(const JsonEncoder.withIndent('  ').convert(result));
  stdout.writeln(jsonEncode(result));
}
