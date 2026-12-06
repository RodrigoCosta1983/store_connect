import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase/app_environment.dart';
import 'package:flutter/foundation.dart';
import 'product_label_availability.dart' show productLabelScopeAllowed;
import 'sale_product_search.dart';

bool saleCodSearchEnabledForStore(String storeId) {
  try {
    return productLabelScopeAllowed(
          AppConfiguration.environment.projectId,
          storeId,
        ) &&
        (kIsWeb || defaultTargetPlatform == TargetPlatform.android);
  } catch (_) {
    return false;
  }
}

/// Same scoped variant collection and compatibility filters as the catalog reader.
Stream<SaleVariantSearchPage> watchSaleVariantSearch(
  String storeId,
  String productId,
) {
  final db = FirebaseFirestore.instance;
  if (!saleCodSearchEnabledForStore(storeId) ||
      db.app.options.projectId != AppConfiguration.environment.projectId) {
    return Stream.error(
      StateError(
        'Pesquisa de COD não disponível para esta loja ou plataforma.',
      ),
    );
  }
  return db
      .collection('stores')
      .doc(storeId)
      .collection('products')
      .doc(productId)
      .collection('variants')
      .where('productId', isEqualTo: productId)
      .where('variantSchemaVersion', isEqualTo: 1)
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => SaleVariantSearchPage(
          storeId: storeId,
          productId: productId,
          rows: {for (final doc in snapshot.docs) doc.id: doc.data()},
          fromServer: !snapshot.metadata.isFromCache,
          pendingWrites: snapshot.metadata.hasPendingWrites,
        ),
      );
}
