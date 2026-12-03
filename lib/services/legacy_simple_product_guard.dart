import '../models/cart_item_model.dart';
import 'product_variants_form_draft.dart';

/// Refusal only: never strips a variant identity or routes it to a simple writer.
/// This client check does not replace server admission and Firestore Rules.
void requireLegacySimpleItems(Iterable<CartItem> items) {
  for (final item in items) {
    final history = item.historicalSnapshot;
    if (item.variantId != null ||
        ['parentName', 'variantName', 'attributes'].any(history.containsKey)) {
      throw StateError('Produto com variantes exige o fluxo F10 de venda.');
    }
  }
}

/// Called on the snapshot read inside the transaction, before any stock write.
void requireLegacySimpleProduct(Map<String, dynamic> product) {
  if (hasVariantProductMetadata(product)) {
    throw StateError('Produto com variantes exige o fluxo F10 de venda.');
  }
}
