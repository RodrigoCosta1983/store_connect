import 'package:flutter_test/flutter_test.dart';
import 'package:store_connect/models/sale_order_model.dart';
import 'package:store_connect/models/sale_payment_allocation.dart';
import 'package:store_connect/services/commercial_checkout_legacy_guard.dart';
import 'package:store_connect/services/sale_mutation_command.dart';
import 'package:store_connect/services/web_split_checkout.dart';
import 'split_global_support.dart' as fixture;

const alpha = {'projectId': 'demo-web-split', 'storeId': 'isolated-alpha', 'uid': 'owner'};
const beta = {'projectId': 'demo-web-split', 'storeId': 'isolated-beta', 'uid': 'owner'};
Map<String, dynamic> command(String id, [Map<String, dynamic> scope = alpha]) => fixture.command(id)..['scope'] = scope;
WebSplitCheckout checkout(fixture.FakeBackend backend, fixture.MemoryAtomic store,
    {Map<String, dynamic> scope = alpha, Future<void> Function()? gate,
    Future<Map<String, dynamic>> Function()? current,
    Future<Map<String, dynamic>> Function(String, Map<String, dynamic>)? call}) =>
  WebSplitCheckout(store: store, scope: scope, currentScope: current ?? () async => scope,
    gate: gate ?? () async {}, noOldPending: () async {}, call: call ?? backend.call,
    querySingle: (c) async => {'status': 'not-recorded', 'requestId': c['requestId']});

void main() {
  test('another store uses the same two-payment protocol exactly once', () async {
    final backend = fixture.FakeBackend(), service = checkout(backend, fixture.MemoryAtomic());
    final original = command('alpha-two'), before = saleJson(original);
    await service.prepare(original, cartHash: 'cart');
    expect((await service.firstSend())['status'], 'confirmed');
    expect(backend.writes, 1); expect(backend.stock, 9);
    expect(saleJson(original), before);
    expect((await service.pending())!['command']['payments'], original['payments']);
    await expectLater(service.firstSend(), throwsStateError);
    expect(backend.writes, 1);
  });
  test('a second distinct store keeps all four original paid-now amounts', () async {
    final backend = fixture.FakeBackend(), service = checkout(backend, fixture.MemoryAtomic(), scope: beta);
    final original = command('beta-four', beta);
    original['payments'] = [for (final method in instantPaymentMethods) {'method': method, 'amountCents': 2500}];
    await service.prepare(original, cartHash: 'cart');
    expect((await service.firstSend())['status'], 'confirmed');
    expect((await service.pending())!['command']['payments'], original['payments']);
    expect(backend.writes, 1); expect(backend.stock, 9);
  });
  test('lost response preserves the original command and only queries after reopening', () async {
    final values = <String, String>{}, backend = fixture.FakeBackend()..lost = true;
    var service = checkout(backend, fixture.MemoryAtomic(values));
    final original = command('lost'), bytes = saleJson(original);
    await service.prepare(original, cartHash: 'cart');
    await expectLater(service.firstSend(), throwsA(anything));
    service = checkout(backend, fixture.MemoryAtomic(values));
    expect((await service.pending())!['state'], 'unknown');
    backend.alwaysMissing = true;
    expect((await service.consult())['status'], 'not-recorded');
    await expectLater(service.firstSend(), throwsStateError);
    expect(backend.writes, 1); expect(saleJson((await service.pending())!['command']), bytes);
  });
  test('policy cutover after not-recorded blocks sending and freezes uncertainty', () async {
    final backend = fixture.FakeBackend(); var allowed = true;
    final service = checkout(backend, fixture.MemoryAtomic(), gate: () async {
      if (!allowed) { throw StateError('synthetic protected policy'); }
    }, call: (endpoint, payload) async {
      final result = await backend.call(endpoint, payload);
      if (endpoint == 'getSplitPaymentSaleResultV1') { allowed = false; }
      return result;
    });
    final original = command('cutover'); await service.prepare(original, cartHash: 'cart');
    await expectLater(service.firstSend(), throwsStateError);
    expect(backend.writes, 0); expect(backend.queries, 1);
    expect((await service.pending())!['state'], 'unknown');
    expect((await service.pending())!['command'], original);
  });
  for (final field in ['uid', 'storeId', 'projectId']) {
    test('replacement of $field refuses transport without adopting another scope', () async {
      final backend = fixture.FakeBackend(); var current = Map<String, dynamic>.from(alpha);
      final service = checkout(backend, fixture.MemoryAtomic(), current: () async => current);
      await service.prepare(command('changed-$field'), cartHash: 'cart');
      current = {...current, field: 'synthetic-foreign'};
      await expectLater(service.firstSend(), throwsStateError);
      expect(backend.writes, 0); expect(backend.queries, 0);
    });
  }
  test('two stores retain separate ledgers even with the same request ID', () async {
    final values = <String, String>{}, one = fixture.FakeBackend(), two = fixture.FakeBackend();
    final a = checkout(one, fixture.MemoryAtomic(values));
    final b = checkout(two, fixture.MemoryAtomic(values), scope: beta);
    await a.prepare(command('same'), cartHash: 'alpha');
    await b.prepare(command('same', beta), cartHash: 'beta');
    expect(a.key, isNot(b.key)); expect(a.family, isNot(b.family));
    await a.firstSend(); await b.firstSend();
    expect(one.writes, 1); expect(two.writes, 1);
    expect((await a.pending())!['command']['scope'], alpha);
    expect((await b.pending())!['command']['scope'], beta);
  });
  test('two tabs compete for one family and only one initial send succeeds', () async {
    final values = <String, String>{}, backend = fixture.FakeBackend();
    final a = checkout(backend, fixture.MemoryAtomic(values)), b = checkout(backend, fixture.MemoryAtomic(values));
    final outcomes = await Future.wait([
      a.prepare(command('tab-a'), cartHash: 'cart').then((_) => true).catchError((_) => false),
      b.prepare(command('tab-b'), cartHash: 'cart').then((_) => true).catchError((_) => false),
    ]);
    expect(outcomes.where((value) => value), hasLength(1));
    await Future.wait([a.firstSend().catchError((_) => {'status': 'blocked'}), b.firstSend().catchError((_) => {'status': 'blocked'})]);
    expect(backend.writes, 1); expect(backend.stock, 9);
  });
  test('invalid amounts, duplicate methods and deferred payments fail before transport', () async {
    final backend = fixture.FakeBackend();
    for (final payments in [
      [{'method': 'Dinheiro', 'amountCents': 5000}, {'method': 'Fiado', 'amountCents': 5000}],
      [{'method': 'Dinheiro', 'amountCents': 5000}, {'method': 'Dinheiro', 'amountCents': 5000}],
      [{'method': 'Dinheiro', 'amountCents': 0}, {'method': 'PIX', 'amountCents': 10000}],
      [{'method': 'Dinheiro', 'amountCents': 5000}, {'method': 'PIX', 'amountCents': 4999}],
    ]) {
      final service = checkout(backend, fixture.MemoryAtomic());
      await expectLater(service.prepare(command('invalid')..['payments'] = payments, cartHash: 'cart'), throwsA(anything));
    }
    expect(backend.writes, 0); expect(backend.queries, 0);
  });
  test('another active protocol cannot be replaced by a new split intention', () async {
    final store = fixture.MemoryAtomic(), backend = fixture.FakeBackend();
    store.values[commercialSaleFamilyKey(alpha['projectId']!, alpha['storeId']!)] =
      sealCommercialSaleFamily(alpha, 'instant', 'original', 'original-key', 'active');
    final service = checkout(backend, store), before = Map<String, String>.from(store.values);
    await expectLater(service.prepare(command('new'), cartHash: 'cart'), throwsStateError);
    expect(store.values, before); expect(backend.writes, 0); expect(backend.queries, 0);
  });
  test('history retains the original paid means and amounts', () {
    final sale = SaleOrder(id: 'synthetic', totalAmount: 100, products: [], createdAt: DateTime(2026),
      isPaid: true, paymentMethod: 'Misto', payments: const [SalePaymentAllocation('Dinheiro', 5000),
      SalePaymentAllocation('Cartão de crédito', 5000)], notes: '', storeId: alpha['storeId']!,
      totalPaidAmount: 100, installmentCount: 0, installments: []);
    expect(sale.paymentDescription, contains('Dinheiro'));
    expect(sale.paymentDescription, contains('Cartão de crédito'));
    expect(sale.payments.map((p) => p.toJson()).toList(), [
      {'method': 'Dinheiro', 'amountCents': 5000}, {'method': 'Cartão de crédito', 'amountCents': 5000}]);
    expect(sale.totalAmount, 100); expect(sale.isPaid, true);
  });
}
