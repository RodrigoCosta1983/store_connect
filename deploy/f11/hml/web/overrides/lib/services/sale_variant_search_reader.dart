import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase/app_environment.dart';
import 'sale_product_search.dart';

bool get saleCodSearchHml {
  try {
    return AppConfiguration.environment == AppEnvironment.hml;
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
  if (!saleCodSearchHml || db.app.options.projectId != 'store-connect-hml') {
    return Stream.error(
      StateError('Pesquisa de COD disponível somente em HML.'),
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
