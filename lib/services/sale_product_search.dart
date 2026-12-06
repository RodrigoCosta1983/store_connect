import 'dart:async';
import 'package:flutter/foundation.dart';
import 'product_cod_service.dart';
import 'variant_label.dart';

class SaleVariantSearchPage {
  final String storeId, productId;
  final Map<String, Map<String, dynamic>> rows;
  final bool fromServer, pendingWrites;
  const SaleVariantSearchPage({
    required this.storeId,
    required this.productId,
    required this.rows,
    required this.fromServer,
    this.pendingWrites = false,
  });
}

typedef SaleVariantSearchReader =
    Stream<SaleVariantSearchPage> Function(String productId);

/// Informative local search only; never resolves an identity for a commercial write.
class SaleProductSearch extends ChangeNotifier {
  final String storeId;
  final SaleVariantSearchReader reader;
  final _subscriptions = <String, StreamSubscription<SaleVariantSearchPage>>{};
  final _pages = <String, SaleVariantSearchPage>{};
  final _failed = <String>{};
  final _generations = <String, Object>{};
  Map<String, Map<String, dynamic>> _parents = {};
  bool _parentsConfirmed = false, _closed = false, _notifyQueued = false;
  SaleProductSearch({required this.storeId, required this.reader});

  bool get partial =>
      !_parentsConfirmed ||
      _failed.isNotEmpty ||
      _parents.keys.any(
        (id) =>
            !_pages.containsKey(id) ||
            !_pages[id]!.fromServer ||
            _pages[id]!.pendingWrites,
      );
  void _changed() {
    if (_closed || _notifyQueued) return;
    _notifyQueued = true;
    scheduleMicrotask(() {
      _notifyQueued = false;
      if (!_closed) notifyListeners();
    });
  }

  void syncParents(
    Map<String, Map<String, dynamic>> products, {
    required bool confirmed,
  }) {
    if (_closed) return;
    _parentsConfirmed = confirmed;
    _parents = Map.fromEntries(
      products.entries.where(
        (e) =>
            e.value['productKind'] == 'variantParent' &&
            e.value['isArchived'] != true,
      ),
    );
    for (final id in _subscriptions.keys.toList()) {
      if (!_parents.containsKey(id)) {
        unawaited(_subscriptions.remove(id)!.cancel());
        _pages.remove(id);
        _failed.remove(id);
        _generations.remove(id);
      }
    }
    for (final id in _parents.keys) {
      if (_subscriptions.containsKey(id)) continue;
      final generation = Object();
      _generations[id] = generation;
      _subscriptions[id] = reader(id).listen(
        (page) {
          if (_closed ||
              !_parents.containsKey(id) ||
              !identical(_generations[id], generation))
            return;
          if (page.storeId != storeId || page.productId != id) {
            _pages.remove(id);
            _failed.add(id);
          } else {
            _pages[id] = page;
            _failed.remove(id);
          }
          _changed();
        },
        onError: (Object error) {
          if (!_closed && identical(_generations[id], generation)) {
            _pages.remove(id);
            _failed.add(id);
            _changed();
          }
        },
      );
    }
  }

  Map<String, String> variantLabels(String productId, String query) {
    final term = normalizeProductCod(query);
    if (_closed ||
        term.isEmpty ||
        !_parents.containsKey(productId) ||
        _failed.contains(productId))
      return {};
    final parent = _parents[productId]!;
    final result = <String, String>{};
    for (final entry
        in _pages[productId]?.rows.entries ??
            const Iterable<MapEntry<String, Map<String, dynamic>>>.empty()) {
      final row = entry.value, cod = row['cod'];
      if (row['productId'] != productId ||
          row['variantSchemaVersion'] != 1 ||
          row['isArchived'] == true ||
          cod is! String ||
          !normalizeProductCod(cod).contains(term))
        continue;
      final attributes = variantAttributeLabel(
        row,
        parent['attributeDefinitions'] as List? ?? const [],
      );
      result[entry.key] =
          'COD ${normalizeProductCod(cod)} · $attributes · Variante ${entry.key} · Produto $productId';
    }
    return result;
  }

  bool matches(String id, Map<String, dynamic> product, String query) =>
      product['isArchived'] != true &&
      (matchesProductSearch(product, query) ||
          variantLabels(id, query).isNotEmpty);
  Map<String, String> selectionFilter(
    String id,
    Map<String, dynamic> product,
    String query,
  ) => matchesProductSearch(product, query) ? {} : variantLabels(id, query);
  void invalidate() {
    _parentsConfirmed = false;
    _parents = {};
    _pages.clear();
    _failed.clear();
    _generations.clear();
    for (final subscription in _subscriptions.values) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _changed();
  }

  @override
  void dispose() {
    invalidate();
    _closed = true;
    super.dispose();
  }
}
