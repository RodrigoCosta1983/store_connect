import 'package:store_connect/services/f12a_scope.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

/// Informative projection only. Never used as a sellable item or stock writer.
class VariantCatalogSummary {
  final String? imageUrl;
  final int? quantity, minimumPriceCents, maximumPriceCents;
  final bool unavailable;
  const VariantCatalogSummary({this.imageUrl, this.quantity,
    this.minimumPriceCents, this.maximumPriceCents, this.unavailable = false});

  String get priceLabel {
    if (minimumPriceCents == null) return unavailable ? 'Preço indisponível' : 'Consultando preço…';
    final money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final minimum = money.format(minimumPriceCents! / 100);
    return maximumPriceCents == minimumPriceCents ? minimum :
      '$minimum – ${money.format(maximumPriceCents! / 100)}';
  }
  String get stockLabel => quantity == null ?
    (unavailable ? 'Estoque indisponível' : 'Consultando estoque…') : '$quantity un. nas variantes';

  static Map<String, dynamic> configuration(Map<String, dynamic> profile,
      String storeId, String productId, String? variantId, [String projectId = 'store-connect-app']) {
    final identity = profile['identity'];
    if (profile['schemaVersion'] != 1 || identity is! Map ||
        identity['projectId'] != projectId || identity['storeId'] != storeId ||
        identity['productId'] != productId || identity['variantId'] != variantId ||
        identity['kind'] != (variantId == null ? 'variantParent' : 'variant') ||
        profile['configuration'] is! Map) {
      throw const FormatException('Perfil comercial de outra identidade ou inválido.');
    }
    return Map<String, dynamic>.from(profile['configuration'] as Map);
  }

  static VariantCatalogSummary fromRows({required String storeId, required String productId,
      required Map<String, dynamic> parentProfile,
      required Map<String, Map<String, dynamic>> variants,
      required Map<String, Map<String, dynamic>> profiles, String projectId = 'store-connect-app'}) {
    final parent = configuration(parentProfile, storeId, productId, null, projectId);
    final image = parent['imageUrl'];
    final base = parent['priceCents'];
    if (image != null && (image is! String || Uri.tryParse(image)?.scheme != 'https') ||
        base != null && (base is! int || base < 0)) {
      throw const FormatException('Configuração comercial inválida.');
    }
    var quantity = 0;
    final optimized = f12AForStore(storeId, projectId: projectId);
    final prices = <int>[];
    int? minimumPrice, maximumPrice;
    for (final entry in variants.entries) {
      final row = entry.value;
      if (row['productId'] != productId || row['variantSchemaVersion'] != 1) {
        throw const FormatException('Variante de outro produto.');
      }
      if (row['isArchived'] == true) continue;
      final stock = row['quantidade'];
      if (stock is! int || stock < 0) throw const FormatException('Estoque inválido.');
      quantity += stock;
      final config = configuration(profiles[entry.key]!, storeId, productId, entry.key, projectId);
      final policy = config['priceCents'];
      final price = !config.containsKey('priceCents') || policy is Map && policy['mode'] == 'inherit' ? base :
        policy is Map && policy['mode'] == 'override' ? policy['value'] : null;
      if (price is! int || price < 0) throw const FormatException('Preço indisponível.');
      if (!optimized) prices.add(price);
      if (minimumPrice == null || price < minimumPrice) minimumPrice = price;
      if (maximumPrice == null || price > maximumPrice) maximumPrice = price;
    }
    if (!optimized) {
      if (prices.isEmpty && base is int) prices.add(base);
      prices.sort();
      return VariantCatalogSummary(imageUrl: image as String?, quantity: quantity,
        minimumPriceCents: prices.isEmpty ? null : prices.first,
        maximumPriceCents: prices.isEmpty ? null : prices.last);
    }
    if (minimumPrice == null && base is int) {
      minimumPrice = base;
      maximumPrice = base;
    }
    return VariantCatalogSummary(imageUrl: image as String?, quantity: quantity,
      minimumPriceCents: minimumPrice,
      maximumPriceCents: maximumPrice);
  }
}

/// Reads the same protected catalog documents as the existing editor.
/// No sales admission, local intent, upload, or write is involved.
Stream<VariantCatalogSummary> watchVariantCatalogSummary(String storeId, String productId) {
  final product = FirebaseFirestore.instance.collection('stores').doc(storeId).collection('products').doc(productId);
  late StreamController<VariantCatalogSummary> controller;
  final subscriptions = <StreamSubscription>[];
  final leaves = <String, StreamSubscription>{};
  final variants = <String, Map<String, dynamic>>{};
  final profiles = <String, Map<String, dynamic>>{};
  Map<String, dynamic>? parent;
  var loaded = false, closed = false;
  void fail(Object error, StackTrace stack) {
    if (!closed) controller.addError(error, stack);
  }
  void emit() {
    if (closed || parent == null || !loaded ||
        variants.entries.any((e) => e.value['isArchived'] != true && !profiles.containsKey(e.key))) return;
    try {
      controller.add(VariantCatalogSummary.fromRows(storeId: storeId, productId: productId,
        parentProfile: parent!, variants: variants, profiles: profiles, projectId: product.firestore.app.options.projectId));
    } catch (error, stack) { fail(error, stack); }
  }
  controller = StreamController<VariantCatalogSummary>(onListen: () {
    subscriptions.add(product.collection('commercialProfiles').doc('current').snapshots().listen((doc) {
      parent = doc.data();
      if (parent == null) { fail(StateError('Perfil do produto indisponível.'), StackTrace.current); return; }
      emit();
    }, onError: fail));
    subscriptions.add(product.collection('variants').where('productId', isEqualTo: productId)
      .where('variantSchemaVersion', isEqualTo: 1).snapshots().listen((query) {
      final ids = query.docs.map((doc) => doc.id).toSet();
      for (final id in leaves.keys.toList()) {
        if (!ids.contains(id)) { unawaited(leaves.remove(id)!.cancel()); profiles.remove(id); }
      }
      variants..clear()..addEntries(query.docs.map((doc) => MapEntry(doc.id, doc.data())));
      loaded = true;
      for (final doc in query.docs) {
        if (doc.data()['isArchived'] == true || leaves.containsKey(doc.id)) continue;
        leaves[doc.id] = doc.reference.collection('commercialProfiles').doc('current').snapshots().listen((profile) {
          if (!variants.containsKey(doc.id)) return;
          final data = profile.data();
          if (data == null) { profiles.remove(doc.id); fail(StateError('Perfil da variante indisponível.'), StackTrace.current); return; }
          profiles[doc.id] = data;
          emit();
        }, onError: fail);
      }
      emit();
    }, onError: fail));
  }, onCancel: () async {
    closed = true;
    await Future.wait([...subscriptions, ...leaves.values].map((subscription) => subscription.cancel()));
  });
  return controller.stream;
}
