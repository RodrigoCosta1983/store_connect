/// Temporary presentation projection of ONE catalog builder invocation.
/// No listeners, cross-snapshot cache, writes or commercial decisions.
class SaleCatalogBuildProjection<T extends Object> {
  final List<T> _docs;
  final Map<String, dynamic> Function(T) _read;
  final Map<T, Map<String, dynamic>> _data = Map.identity();

  SaleCatalogBuildProjection(this._docs, this._read);

  Map<String, dynamic> dataFor(T doc) =>
      _data.putIfAbsent(doc, () => _read(doc));

  List<T> activeSorted() {
    final entries = <({T doc, String name})>[];
    for (final doc in _docs) {
      final data = dataFor(doc);
      if (data['isArchived'] == true) continue;
      entries.add((doc: doc, name: '${data['name'] ?? ''}'.toLowerCase()));
    }
    // Same input order and comparator as the original document sort.
    // No additional tie-breaker or change to search/category rules.
    entries.sort((a, b) => a.name.compareTo(b.name));
    return [for (final entry in entries) entry.doc];
  }
}
