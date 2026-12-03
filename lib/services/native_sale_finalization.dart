import '../data/local/offline_sales_repository.dart';
import 'offline_sale_queue_sync.dart';

enum NativeSaleOutcome { sending, confirmed, confirmedCachePending, offlinePending,
  unknown, rejected, authOrPermission }

/// Operates only on the already persisted identity; cannot create a sale ID.
Future<NativeSaleOutcome> finalizeCapturedNativeSale({
  required String localId, required OfflineSalesRepository repository,
  required OfflineSalesSyncService worker, required Future<bool> Function() online,
}) async {
  try {
    if (!await online()) return NativeSaleOutcome.offlinePending;
    final result = await worker.syncSale(localId);
    final sale = await repository.getSale(localId);
    return switch (sale?.status) {
      'synced' => NativeSaleOutcome.confirmed,
      'confirmedRefreshPending' => NativeSaleOutcome.confirmedCachePending,
      'rejected' => NativeSaleOutcome.rejected,
      'pending' when result.stoppedBecauseNetworkUnavailable => NativeSaleOutcome.offlinePending,
      _ when sale?.lastSyncError?.startsWith('Autenticação, App Check') == true =>
        NativeSaleOutcome.authOrPermission,
      _ => NativeSaleOutcome.unknown,
    };
  } catch (_) {
    return NativeSaleOutcome.unknown;
  }
}
