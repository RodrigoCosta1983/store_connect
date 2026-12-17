import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/services/cash_management.dart';
import '../lib/services/cash_management_reader.dart';
import '../lib/services/cash_management_pdf.dart';
import '../lib/services/sale_mutation_command.dart' show saleHash;

const project = 'store-connect-hml';
const store = 'test-store';

CashFact receiptFact(String requestId, {String? customerId = 'customer-a',
    String? directSaleId, String scopeStore = store, bool pending = false,
    bool invalidHash = false, String? name}) {
  final command = <String, dynamic>{
    'schemaVersion': 1, 'requestId': requestId,
    'scope': {'projectId': project, 'storeId': scopeStore, 'uid': 'test-user'},
    'customerId': customerId, 'saleId': directSaleId, 'amountCents': 11000,
    'paymentMethod': 'Dinheiro',
  };
  final id = 'debt-payment-v1-${saleHash(requestId)}';
  return CashFact(id: id, collection: 'cash_flow', storeId: store,
      date: DateTime.utc(2026, 12, 16, 12), pending: pending,
      data: {'type': 'Entrada', 'amount': 110, 'paymentMethod': 'Dinheiro',
        'description': 'Recebimento de Mãe'},
      receipt: {'protocol': 'receiveDebtPaymentV1', 'schemaVersion': 1,
        'role': 'admin', 'storeId': store, 'cashFlowId': id, 'actorUid': 'test-user',
        'requestHash': invalidHash ? 'invalid' : sha256.convert(utf8.encode(jsonEncode(command))).toString(),
        'command': command, 'result': {'status': 'confirmed', 'requestId': requestId,
          'amountCents': 11000, 'remainingDebtCents': 100, 'replayed': false,
          'applied': [{'saleId': directSaleId ?? 'sale-a', 'installmentIndex': null, 'amountCents': 11000}]}},
      currentCustomerName: name);
}

Future<List<CashFact>> enrich(Iterable<CashFact> facts,
    Map<String, Map<String, dynamic>> names, List<List<String>> calls) =>
    cashEnrichCustomerNames(facts: facts, storeId: store, project: project,
      loadBatch: (ids) async {
        calls.add(ids);
        return {for (final id in ids) if (names.containsKey(id)) id: names[id]!};
      });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('renamed customer comes from receipt ID and preserves original data and totals', () async {
    final f = receiptFact('request-1');
    expect(cashDebtConfirmed(f, project), isTrue);
    final calls = <List<String>>[];
    final enriched = (await enrich([f], {'customer-a': {'name': 'Carlos Mendes', 'storeId': store}}, calls)).single;
    expect(calls, [['customer-a']]);
    expect(cashCustomerReceiptDescription(enriched, project), 'Recebimento de Carlos Mendes');
    expect(enriched.data['description'], 'Recebimento de Mãe');
    expect(enriched.fingerprint, f.fingerprint);
    expect(cashDebtConfirmed(enriched, project), isTrue);
    final day = CashPeriod(DateTime.utc(2026,12,16), DateTime.utc(2026,12,16));
    final before = CashSummary.project(project: project, storeId: store, period: day, records: [f]);
    final after = CashSummary.project(project: project, storeId: store, period: day, records: [enriched]);
    expect(after.debtReceived, 11000);
    expect(after.cashDebt, before.cashDebt);
    expect(after.digest, before.digest);
    expect(cashCustomerReceiptDescription(after.historyFacts.single, project), 'Recebimento de Carlos Mendes');
    final pdf = await cashManagementPdf(summary: after, period: day, storeName: 'Loja sintética');
    expect(pdf.length, greaterThan(1000));
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    final evidence = Platform.environment['SC_F15_NAME_EVIDENCE'];
    if (evidence != null) {
      await File('$evidence/customer-name-synthetic.pdf').writeAsBytes(pdf, flush: true);
    }
  });
  test('missing or foreign customer never becomes a current name', () async {
    final f = receiptFact('request-2', name: 'Nome anterior');
    final calls = <List<String>>[];
    for (final data in <Map<String, Map<String, dynamic>>>[
      {}, {'customer-a': {'name': 'Outra loja', 'storeId': 'other-store'}},
      {'customer-a': {'name': '   '}}
    ]) {
      final result = (await enrich([f], data, calls)).single;
      expect(result.currentCustomerName, isNull);
      expect(cashCustomerReceiptDescription(result, project), 'Recebimento de cliente — cadastro indisponível');
    }
  });
  test('invalid receipt, replaced store, pending and sale-only payment do not look up customer', () async {
    final direct = receiptFact('request-3', customerId: null, directSaleId: 'sale-direct');
    expect(cashDebtConfirmed(direct, project), isTrue);
    final facts = [direct, receiptFact('request-4', invalidHash: true),
      receiptFact('request-5', scopeStore: 'other-store'),
      receiptFact('request-6', pending: true)];
    final calls = <List<String>>[];
    final results = await enrich(facts, {'customer-a': {'name': 'Carlos Mendes'}}, calls);
    expect(calls, isEmpty);
    for (final f in results) {
      expect(cashCustomerReceiptDescription(f, project), isNull);
    }
  });
  test('batch lookup is bounded and deduplicated by customer ID', () async {
    final facts = [for (var i = 0; i < 12; i++) receiptFact('request-batch-$i', customerId: 'customer-$i'),
      receiptFact('request-repeat', customerId: 'customer-0')];
    final calls = <List<String>>[];
    final results = await enrich(facts, {'customer-0': {'name': 'Cliente Atual'}}, calls);
    expect(calls.map((x) => x.length).toList(), [10, 2]);
    expect(calls.expand((x) => x).toSet().length, 12);
    expect(results.first.currentCustomerName, 'Cliente Atual');
    expect(results.last.currentCustomerName, 'Cliente Atual');
  });
}
