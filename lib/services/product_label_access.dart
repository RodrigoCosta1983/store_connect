import 'dart:convert';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'product_label_availability.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../firebase/app_environment.dart';
import 'product_label_data.dart';

bool productLabelsEnabledForStore(String storeId) {
  try {
    return productLabelAvailability(
      projectId: AppConfiguration.environment.projectId,
      storeId: storeId,
      web: kIsWeb,
      android: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    );
  } catch (_) {
    return false;
  }
}

Future<LabelScope> requireLabelScope(String storeId) async {
  final environment = AppConfiguration.environment;
  if (!productLabelsEnabledForStore(storeId))
    throw const FormatException('Etiquetagem não disponível para esta loja.');
  final app = FirebaseFirestore.instance.app;
  environment.validateIdentity(
    projectId: app.options.projectId,
    appId: app.options.appId,
    web: kIsWeb,
  );
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null)
    throw const FormatException('Entre novamente para usar etiquetas.');
  final profile = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .get(const GetOptions(source: Source.server));
  final data = profile.data();
  if (FirebaseAuth.instance.currentUser?.uid != uid ||
      profile.metadata.isFromCache ||
      profile.metadata.hasPendingWrites ||
      data?['storeId'] != storeId ||
      '${data?['accessStatus']}'.toLowerCase() == 'revoked' ||
      ![
        'admin',
        'gerente',
        'operador',
        'caixa',
        'vendedor',
      ].contains(data?['role']))
    throw const FormatException('Sessão ou acesso à loja não confirmado.');
  return LabelScope(environment.projectId, uid, storeId);
}

String labelError(Object error) => error is FormatException
    ? error.message.toString()
    : 'Não foi possível confirmar os dados ou imprimir. Verifique o acesso e a conexão; nenhuma operação comercial foi enviada.';

class ProductLabelBundle {
  final ProductLabelData data;
  final Future<void> Function() verify;
  const ProductLabelBundle(this.data, this.verify);
}

String _signature(ProductLabelData d) => jsonEncode([
  d.scope.projectId,
  d.scope.uid,
  d.scope.storeId,
  d.productId,
  d.variantId,
  d.storeName,
  d.name,
  d.attributes,
  d.cod,
  d.priceCents,
]);
Future<String> _storeName(String storeId) async {
  final snap = await FirebaseFirestore.instance
      .collection('stores')
      .doc(storeId)
      .get(const GetOptions(source: Source.server));
  if (!snap.exists ||
      snap.metadata.isFromCache ||
      snap.metadata.hasPendingWrites)
    throw const FormatException('Nome cadastrado da loja indisponível.');
  final s = snap.data()!, fiscal = s['perfilFiscal'];
  final candidates = [
    s['name'],
    if (fiscal is Map) fiscal['nomeFantasia'],
    if (fiscal is Map) fiscal['razaoSocial'],
  ];
  return candidates.whereType<String>().firstWhere(
    (v) => v.trim().isNotEmpty,
    orElse: () => throw const FormatException('Cadastre o nome da loja.'),
  );
}

Future<ProductLabelData> _simple(String storeId, String id) async {
  final scope = await requireLabelScope(storeId);
  final doc = await FirebaseFirestore.instance
      .collection('stores')
      .doc(storeId)
      .collection('products')
      .doc(id)
      .get(const GetOptions(source: Source.server));
  final name = await _storeName(storeId);
  if (!doc.exists ||
      doc.metadata.isFromCache ||
      doc.metadata.hasPendingWrites ||
      !scope.same(await requireLabelScope(storeId)))
    throw const FormatException('Cadastro ou sessão não confirmado.');
  return ProductLabelData.simple(
    scope: scope,
    productId: id,
    storeName: name,
    product: doc.data()!,
  );
}

Future<ProductLabelBundle> loadSimpleLabel(String storeId, String id) async {
  final data = await _simple(storeId, id);
  return ProductLabelBundle(data, () async {
    if (_signature(data) != _signature(await _simple(storeId, id)))
      throw const FormatException(
        'Cadastro ou preço mudou. Atualize a prévia antes de imprimir.',
      );
  });
}

Future<ProductLabelBundle> loadVariantLabel(
  String storeId,
  String productId,
  String variantId,
  Map<String, dynamic> state,
  Future<Map<String, dynamic>> Function() readState,
) async {
  Future<ProductLabelData> project(Map<String, dynamic> value) async {
    final scope = await requireLabelScope(storeId), rawScope = value['scope'];
    if (rawScope is! Map ||
        rawScope['projectId'] != scope.projectId ||
        rawScope['uid'] != scope.uid ||
        rawScope['storeId'] != storeId ||
        value['productId'] != productId ||
        value['status'] != 'available')
      throw const FormatException(
        'Leitura de variantes pertence a outra sessão.',
      );
    final rows = (value['rows'] as List).whereType<Map>().toList();
    final parents = rows.where((r) => r['variantId'] == null).toList(),
        variants = rows.where((r) => r['variantId'] == variantId).toList();
    if (parents.length != 1 || variants.length != 1)
      throw const FormatException('Selecione exatamente uma variante.');
    final parent = parents.single, variant = variants.single;
    final name = await _storeName(storeId);
    if (!scope.same(await requireLabelScope(storeId)))
      throw const FormatException('Sessão alterada.');
    return ProductLabelData.variant(
      scope: scope,
      productId: productId,
      variantId: variantId,
      storeName: name,
      parent: Map<String, dynamic>.from(parent['data'] as Map),
      variant: Map<String, dynamic>.from(variant['data'] as Map),
      parentCommercial: Map<String, dynamic>.from(
        parent['commercial']['configuration'] as Map,
      ),
      variantCommercial: Map<String, dynamic>.from(
        variant['commercial']['configuration'] as Map,
      ),
    );
  }

  final data = await project(
    state,
  ); // Uses the already-loaded management state.
  return ProductLabelBundle(data, () async {
    if (_signature(data) != _signature(await project(await readState())))
      throw const FormatException(
        'Cadastro ou preço mudou. Atualize a prévia antes de imprimir.',
      );
  });
}
