import 'dart:convert';
import '../data/local/sale_mutation_store.dart';
import 'commercial_checkout_legacy_guard.dart';
import 'sale_mutation_command.dart';
import '../models/sale_payment_allocation.dart';

/// Only simple online sales. Storage transaction commits before any network IO.
class WebSplitCheckout {
  final AtomicSaleMutationStore store;
  final Map<String, dynamic> scope;
  final Future<Map<String, dynamic>> Function() currentScope;
  final Future<void> Function() gate, noOldPending;
  final Future<Map<String, dynamic>> Function(String, Map<String, dynamic>)
  call;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) querySingle;
  WebSplitCheckout({
    required this.store,
    required Map<String, dynamic> scope,
    required this.currentScope,
    required this.gate,
    required this.noOldPending,
    required this.call,
    required this.querySingle,
  }) : scope = Map.unmodifiable(scope);
  String get key => 'checkout-v1:web-split:${saleHash(scope)}:active';
  String get family =>
      commercialSaleFamilyKey(scope['projectId'], scope['storeId']);
  String seal(Map<String, dynamic> value) =>
      saleJson({...value, 'integrity': saleHash(value)});
  Map<String, dynamic> decode(String raw) {
    final v = saleObject(jsonDecode(raw)), i = v.remove('integrity');
    if (i != saleHash(v) ||
        saleJson(v['scope']) != saleJson(scope) ||
        ![
          'prepared',
          'unknown',
          'confirmed',
          'rejected',
          'acknowledged',
        ].contains(v['state']))
      { throw StateError('Intenção inválida. Preserve os dados.'); }
    return v;
  }

  Future<void> check() async {
    if (saleJson(await currentScope()) != saleJson(scope))
      { throw StateError('Conta ou loja alterada. Intenção preservada.'); }
  }

  Future<Map<String, dynamic>?> pending() async {
    await check();
    final r = await store.read(key);
    if (r == null) { return null; }
    final v = decode(r);
    return v['state'] == 'acknowledged' ? null : v;
  }

  Future<void> prepare(
    Map<String, dynamic> command, {
    required String cartHash,
    String kind = 'split',
  }) async {
    await check();
    await gate();
    await noOldPending();
    await check();
    final frozen = saleObject(jsonDecode(saleJson(command)));
    if (saleJson(frozen['scope']) != saleJson(scope) ||
        frozen['requestId'] != frozen['saleId'] ||
        !['split', 'single'].contains(kind))
      { throw StateError('Escopo inválido.'); }
    if (kind == 'split') {
      final v = {...frozen}..remove('createdAtMs');
      SaleMutationCommand.fromJson({
        ...v,
        'schemaVersion': 2,
        'origin': 'online',
        'saleKind': 'instant',
      });
      if (frozen['schemaVersion'] != 1 ||
          frozen['paymentMethod'] != splitPaymentMethod ||
          frozen['createdAtMs'] is! int)
        { throw StateError('Contrato split inválido.'); }
    }
    final value = seal({
      'scope': scope,
      'kind': kind,
      'state': 'prepared',
      'command': frozen,
      'cartHash': cartHash,
    });
    await store.transact<void>(
      SaleAtomicScope(namespace: 'checkout-v1:', keys: [key, family]),
      (snap) {
        final raw = snap.values[key];
        if ((raw != null && decode(raw)['state'] != 'acknowledged') ||
            readCommercialSaleFamily(snap.values[family])?['state'] == 'active')
          { throw StateError(
            'Outra venda está pendente. Consulte o comprovante.',
          ); }
        return SaleAtomicPlan(
          writes: {
            key: value,
            family: sealCommercialSaleFamily(
              scope,
              'instant',
              frozen['requestId'],
              key,
              'active',
            ),
          },
          value: null,
        );
      },
    );
  }

  Future<Map<String, dynamic>> firstSend() async {
    await check();
    await gate();
    final raw = await store.read(key);
    if (raw == null) { throw StateError('Sem intenção.'); }
    final v = decode(raw);
    if (v['state'] != 'prepared' || v['kind'] != 'split')
      { throw StateError('Envio inicial indisponível; somente consultar.'); }
    if (!await store.compareAndSet(key, raw, seal({...v, 'state': 'unknown'})))
      { throw StateError('Outra aba já assumiu esta intenção.'); }
    // Sealing unknown BEFORE the first network call prevents a second tab/send.
    final command = saleObject(v['command']);
    try {
      var result = await call('getSplitPaymentSaleResultV1', command);
      await check();
      verify(result, command);
      if (result['status'] == 'not-recorded') {
        await gate();
        await check();
        result = await call('syncSplitPaymentSaleV1', command);
        await check();
      }
      return await saveResult(result);
    } catch (_) {
      rethrow;
    } // Durable unknown stays locked; no fallback, retry or new ID.
  }

  void verify(Map<String, dynamic> r, Map<String, dynamic> c) {
    if (![
          'confirmed',
          'rejected',
          'not-recorded',
          'identity-conflict',
        ].contains(r['status']) ||
        r['requestId'] != c['requestId'] ||
        (r['saleId'] != null && r['saleId'] != c['saleId']) ||
        (r['status'] == 'confirmed' &&
            (r['saleId'] != c['saleId'] ||
                r['totalCents'] != c['expectedTotalCents']))) {
      throw StateError('Comprovante incompatível. Intenção preservada.');
    }
  }

  Future<Map<String, dynamic>> saveResult(Map<String, dynamic> r) async {
    await check();
    final raw = await store.read(key);
    if (raw == null) { throw StateError('Intenção indisponível.'); }
    final v = decode(raw);
    verify(r, saleObject(v['command']));
    final terminal = ['confirmed', 'rejected'].contains(r['status']);
    if (terminal &&
        !await store.compareAndSet(
          key,
          raw,
          seal({...v, 'state': r['status'], 'result': r}),
        ))
      { throw StateError('Resultado concorrente. Consulte novamente.'); }
    return r;
  }

  Future<Map<String, dynamic>> consult() async {
    await check();
    final v = await pending();
    if (v == null) { throw StateError('Sem intenção.'); }
    if (['confirmed', 'rejected'].contains(v['state']))
      { return saleObject(v['result']); }
    final cmd = saleObject(v['command']);
    final r = v['kind'] == 'single'
        ? await querySingle(cmd)
        : await call('getSplitPaymentSaleResultV1', cmd);
    // Never obey canAutoResend here, including not-recorded. This is query-only.
    await check();
    return saveResult(r);
  }

  Future<void> markSingleUnknown() async {
    final raw = await store.read(key);
    if (raw == null) { throw StateError('Intenção indisponível.'); }
    final v = decode(raw);
    if (v['kind'] != 'single' ||
        v['state'] != 'prepared' ||
        !await store.compareAndSet(key, raw, seal({...v, 'state': 'unknown'})))
      { throw StateError('Checkout concorrente.'); }
  }

  Future<void> acknowledge() async {
    await check();
    await store.transact<void>(
      SaleAtomicScope(namespace: 'checkout-v1:', keys: [key, family]),
      (snap) {
        final raw = snap.values[key];
        if (raw == null) { throw StateError('Sem resultado.'); }
        final v = decode(raw),
            lock = readCommercialSaleFamily(snap.values[family]);
        if (!['confirmed', 'rejected'].contains(v['state']) ||
            lock?['reference'] != key ||
            lock?['identity'] != v['command']['requestId'])
          { throw StateError('Resultado não terminal ou trava de outra origem.'); }
        return SaleAtomicPlan(
          writes: {
            key: seal({...v, 'state': 'acknowledged'}),
            family: sealCommercialSaleFamily(
              scope,
              'instant',
              v['command']['requestId'],
              key,
              'idle',
            ),
          },
          value: null,
        );
      },
    );
  }

  Future<void> close() => store.close();
}
