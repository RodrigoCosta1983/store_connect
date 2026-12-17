import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'product_label_access.dart';
import 'product_label_data.dart';
import 'product_code_lookup.dart';

abstract class CodCatalogPort extends ChangeNotifier {
  LabelScope get scope;
  ProductCodeLookup get index;
  int get initialDocuments;
  bool get readyForInput => index.ready;
  Future<LabelScope> checkScope();
  Future<CodCandidate> resolve(String cod) async =>
      index.resolve(cod, await checkScope());
  Future<Map<String, dynamic>> readCurrent(CodCandidate candidate);
  Future<void> close();
}

typedef CodReadCall =
    Future<Map<String, dynamic>> Function(Map<String, dynamic>);

class F11CatalogSource extends CodCatalogPort {
  @override
  final LabelScope scope;
  @override
  late final index = ProductCodeLookup(scope);
  final CodReadCall call;
  final Future<LabelScope> Function() currentScope;
  StreamSubscription<User?>? _auth;
  bool _closed = false;
  Map<String, dynamic>? _product;
  CodCandidate? _candidate;
  F11CatalogSource._(this.scope, this.call, this.currentScope);
  @visibleForTesting
  factory F11CatalogSource.forTesting(
    LabelScope scope,
    CodReadCall call,
    Future<LabelScope> Function() currentScope,
  ) => F11CatalogSource._(scope, call, currentScope);
  @override
  int get initialDocuments => 0;
  @override
  bool get readyForInput => !_closed;
  static Future<CodCatalogPort> open(String storeId) async {
    final scope = await requireLabelScope(storeId);
    final sdk = FirebaseFunctions.instanceFor(region: 'us-central1');
    final source = F11CatalogSource._(scope, (data) async {
      try {
        final result = await sdk
            .httpsCallableFromUrl(
              'https://us-central1-store-connect-hml.cloudfunctions.net/resolveProductByCodV1',
              options: HttpsCallableOptions(
                timeout: const Duration(seconds: 60),
              ),
            )
            .call(data);
        return Map<String, dynamic>.from(result.data as Map);
      } on FirebaseFunctionsException {
        throw const FormatException(
          'Não foi possível confirmar o COD. Confira a conexão, o acesso e a verificação da loja.',
        );
      }
    }, () => requireLabelScope(storeId));
    source._auth = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u?.uid != scope.uid) {
        source.index.invalidate();
        source.notifyListeners();
      }
    });
    return source;
  }

  @override
  Future<LabelScope> checkScope() async {
    if (_closed || !scope.isHml)
      throw const FormatException('Leitura HML encerrada.');
    final current = await currentScope();
    if (!scope.same(current)) {
      index.invalidate();
      throw const FormatException('Sessão ou loja alterada. Leia novamente.');
    }
    return current;
  }

  @override
  Future<CodCandidate> resolve(String raw) async {
    index.invalidate();
    _product = null;
    _candidate = null;
    final cod = labelCod(raw);
    final generation = index.revision;
    await checkScope();
    final result = await call({
      'scope': {
        'projectId': scope.projectId,
        'uid': scope.uid,
        'storeId': scope.storeId,
      },
      'cod': cod,
    });
    await checkScope();
    if (_closed || generation != index.revision)
      throw const FormatException('Resposta de uma sessão anterior.');
    final s = result['scope'];
    if (s is! Map ||
        s.length != 3 ||
        s['projectId'] != scope.projectId ||
        s['uid'] != scope.uid ||
        s['storeId'] != scope.storeId ||
        result['cod'] != cod)
      throw const FormatException('Identidade da resposta não confirmada.');
    if (result['status'] != 'available') {
      final reason = result['reason'];
      throw FormatException(
        reason == 'collision'
            ? 'COD duplicado. Nenhum item selecionado.'
            : result['status'] == 'not-found'
            ? 'COD não encontrado.'
            : result['status'] == 'historical'
            ? 'COD histórico inativo. Use o código atual.'
            : reason == 'archived'
            ? 'Item arquivado.'
            : 'COD sem comprovação suficiente ou cadastro inválido.',
      );
    }
    final identity = result['identity'];
    bool id(Object? v) =>
        v is String && v.isNotEmpty && v.trim() == v && !v.contains('/');
    if (identity is! Map ||
        identity.length != 2 ||
        !id(identity['productId']) ||
        identity['variantId'] != null && !id(identity['variantId']))
      throw const FormatException('Identidade do item inválida.');
    final candidate = CodCandidate(
      productId: identity['productId'] as String,
      variantId: identity['variantId'] as String?,
      cod: cod,
    );
    if (candidate.variantId == null) {
      if (result['product'] is! Map)
        throw const FormatException('Produto incompleto.');
      final data = Map<String, dynamic>.from(result['product'] as Map);
      if (data['cod'] != cod)
        throw const FormatException('COD do item divergente.');
      ProductLabelData.simple(
        scope: scope,
        productId: candidate.productId,
        storeName: 'Leitura HML',
        product: data,
      );
      if (data['quantidade'] is! int || (data['quantidade'] as int) < 0)
        throw const FormatException('Saldo inválido.');
      _product = data;
    } else {
      _product = {'cod': cod, 'productId': candidate.productId};
    }
    _candidate = candidate;
    index.acceptVerified(candidate, scope);
    return candidate;
  }

  @override
  Future<Map<String, dynamic>> readCurrent(CodCandidate candidate) async {
    await checkScope();
    if (!identical(candidate, _candidate) || _product == null || !index.ready)
      throw const FormatException('Leitura do COD desatualizada.');
    return Map<String, dynamic>.from(_product!);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    index.invalidate();
    _product = null;
    _candidate = null;
    await _auth?.cancel();
    dispose();
  }
}
