import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'hml_pilot_checkout.dart';
import 'sale_mutation_command.dart';

/// UI adapter for the already published protected protocols. It never converts
/// a legacy pending command. Unknown results retain the original pilot slot.
class ProtectedWebOperations {
  final Future<PilotWebRouter?> Function(String) open;
  ProtectedWebOperations({Future<PilotWebRouter?> Function(String)? open})
      : open = open ?? HmlPilotCheckout.open;

  Future<Map<String, dynamic>?> run(String storeId, String kind, {
    Map<String, dynamic> fields = const {},
    Map<String, dynamic>? expectedScope,
    required bool Function() isCurrent,
    bool recoverOnly = false,
    bool acknowledgeConfirmed = false,
  }) async {
    final router = await open(storeId);
    if (router == null) return null;
    try {
      void check() {
        if (!isCurrent() || router.writer.scope['storeId'] != storeId ||
            expectedScope != null && !mapEquals(router.writer.scope, expectedScope)) {
          throw StateError('Sessão alterada. Intenção preservada na origem.');
        }
      }
      check();
      if (!await router.protected()) { check(); return null; }
      check();
      if (!{'deferred','cash','debt','productCreate','productUpdate'}.contains(kind)) {
        throw StateError('Operação protegida não suportada por esta interface.');
      }
      if (recoverOnly) {
        final pending = await router.writer.pending();
        if (pending == null || pending['kind'] != kind) {
          throw StateError('Sem intenção original desta operação. Nada foi enviado.');
        }
        final command = saleObject(saleObject(pending['envelope'])['command']);
        // A debt result belongs to the customer/sale displayed by the operator.
        if (kind == 'debt' && fields.entries.any((e) => command[e.key] != e.value)) {
          throw StateError('O recebimento pendente pertence a outro destino.');
        }
        final result = await router.recoverOnly(expectedKind:kind,
          acknowledge:acknowledgeConfirmed);
        check();
        return result;
      }
      final result = await router.submit(kind, fields, requireProtected:true,
        acknowledgeConfirmed:acknowledgeConfirmed);
      check();
      return result;
    } finally { await router.close(); }
  }

  Future<Map<String, dynamic>?> cashConsult(
      String storeId, {
      required Map<String,dynamic> expectedScope,
      required bool Function() isCurrent,
      required bool lookup,
  }) async {
    final router = await open(storeId);
    if (router == null) return null;
    try {
      void check() {
        if (!isCurrent() ||
            router.writer.scope['storeId'] != storeId ||
            !mapEquals(router.writer.scope, expectedScope)) {
          throw StateError('Sessão comercial alterada.');
        }
      }
      check();
      final protected = await router.protected();
      check();
      if (!protected) return null;

      final pending = await router.writer.pending();
      check();

      if (pending == null) {
        if (lookup) throw StateError('Sem intenção original.');
        return {'pending': null};
      }

      if (pending['kind'] != 'cash') {
        throw StateError('Outra operação comercial pendente.');
      }

      if (!lookup) {
        return {'pending': {
          'status': pending['status'],
          'localTerminal':
              {'confirmed','rejected'}.contains(pending['status']),
        }};
      }

      final result = await router.writer.recover(
        allowFirstSend: false,
        expectedKind: 'cash',
        expectedEnvelope: saleObject(pending['envelope']),
      );

      check();
      final saved = await router.writer.pending();
      check();

      return {'pending': {
        ...result,
        'localTerminal': saved != null &&
            saved['kind'] == 'cash' &&
            saved['status'] == result['status'] &&
            {'confirmed','rejected'}.contains(saved['status']) &&
            saleJson(saved['envelope']) ==
                saleJson(pending['envelope']),
      }};
    } finally {
      await router.close();
    }
  }

  /// Explicit UI acknowledgement only. No query, send, new ID or slot clearing
  /// is allowed while the result is unknown or belongs to a different operation.
  Future<bool> acknowledge(String storeId, String kind,
      {required bool Function() isCurrent}) async {
    final router = await open(storeId);
    if (router == null) return false;
    try {
      if (!isCurrent()) throw StateError('Sessão alterada.');
      if (!await router.protected()) return false;
      final pending = await router.writer.pending();
      if (!isCurrent()) throw StateError('Sessão alterada.');
      if (pending == null) return true;
      if (pending['kind'] != kind || !{'confirmed','rejected'}.contains(pending['status'])) {
        throw StateError('Operação pendente preservada. Consulte seu resultado original.');
      }
      final command = saleObject(saleObject(pending['envelope'])['command']);
      await router.writer.acknowledge(expectedRequestId:command['requestId'] as String);
      return true;
    } finally { await router.close(); }
  }
}

/// Same requestId and JSON payload as the safe legacy product editor. The
/// existing server adapter revalidates scope, stockIntent, COD and lots.
Map<String,dynamic> protectedProductFields(Map<String,dynamic> payload) {
  final frozen = saleObject(jsonDecode(jsonEncode(payload)))..remove('queryOnly');
  return {'schemaVersion':1,'payloadJson':jsonEncode(frozen)};
}
