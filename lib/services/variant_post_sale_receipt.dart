import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/sale_order_model.dart';
import '../widgets/post_sale_receipt_prompt.dart';

/// F10 checks its actor/store scope before reading the saved receipt. The
/// homologated shared dialog and printing service keep their existing contract.
PostSaleReceiptPrompt createVariantReceiptPrompt({
  required Future<bool> Function() verifyScope,
  Future<SaleOrder> Function(String storeId, String saleId)? loadSavedSale,
}) => PostSaleReceiptPrompt(loadSavedSale: (storeId, saleId) async {
  if (!await verifyScope()) throw StateError('receipt-scope-changed');
  final SaleOrder order;
  if (loadSavedSale != null) {
    order = await loadSavedSale(storeId, saleId);
  } else {
    final snapshot = await FirebaseFirestore.instance.collection('stores')
        .doc(storeId).collection('sales').doc(saleId)
        .get(const GetOptions(source: Source.server));
    if (!snapshot.exists || snapshot.metadata.hasPendingWrites ||
        snapshot.metadata.isFromCache || snapshot.id != saleId ||
        snapshot.data()?['storeId'] != storeId) {
      throw StateError('saved-sale-not-confirmed');
    }
    order = SaleOrder.fromFirestore(snapshot);
  }
  if (!await verifyScope()) throw StateError('receipt-scope-changed');
  return order;
});
