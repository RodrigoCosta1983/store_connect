import 'dart:async';
import 'package:flutter/material.dart';
import '../services/variant_catalog_summary.dart';

typedef VariantCatalogWatcher = Stream<VariantCatalogSummary> Function(String storeId, String productId);

class VariantCatalogSummaryBuilder extends StatefulWidget {
  final String storeId;
  final List<String> productIds;
  final Widget Function(BuildContext, Map<String, VariantCatalogSummary>) builder;
  final VariantCatalogWatcher? watcher;
  const VariantCatalogSummaryBuilder({super.key, required this.storeId,
    required this.productIds, required this.builder, this.watcher});
  @override State<VariantCatalogSummaryBuilder> createState() => _SummaryState();
}
class _SummaryState extends State<VariantCatalogSummaryBuilder> {
  final values = <String, VariantCatalogSummary>{};
  final subscriptions = <String, StreamSubscription<VariantCatalogSummary>>{};
  int generation = 0;
  @override void initState() { super.initState(); reconcile(); }
  @override void didUpdateWidget(covariant VariantCatalogSummaryBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storeId != widget.storeId || oldWidget.watcher != widget.watcher) {
      generation++;
      for (final subscription in subscriptions.values) { unawaited(subscription.cancel()); }
      subscriptions.clear(); values.clear();
    }
    reconcile();
  }
  void reconcile() {
    final ids = widget.productIds.toSet();
    for (final id in subscriptions.keys.toList()) {
      if (!ids.contains(id)) { unawaited(subscriptions.remove(id)!.cancel()); values.remove(id); }
    }
    final current = generation;
    for (final id in ids) {
      if (subscriptions.containsKey(id)) continue;
      subscriptions[id] = (widget.watcher ?? watchVariantCatalogSummary)(widget.storeId, id).listen((value) {
        if (mounted && current == generation && widget.productIds.contains(id)) setState(() => values[id] = value);
      }, onError: (Object error) {
        if (mounted && current == generation && widget.productIds.contains(id)) {
          setState(() => values[id] = const VariantCatalogSummary(unavailable: true));
        }
      });
    }
  }
  @override void dispose() {
    generation++;
    for (final subscription in subscriptions.values) { unawaited(subscription.cancel()); }
    super.dispose();
  }
  @override Widget build(BuildContext context) => widget.builder(context, Map.unmodifiable(values));
}
