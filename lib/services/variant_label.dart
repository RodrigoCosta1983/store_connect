/// Resolves the stored attribute identities without changing product data.
String variantAttributeLabel(Map<String, dynamic> variant, List<dynamic> definitions) {
  final pairs = variant['attributes'] as List? ?? const [];
  final selected = <String, String>{
    for (final raw in pairs)
      if (raw is Map && raw['attributeId'] is String && raw['valueId'] is String)
        raw['attributeId'] as String: raw['valueId'] as String,
  };
  final labels = <String>[];
  for (final raw in definitions) {
    if (raw is! Map) continue;
    final valueId = selected[raw['attributeId']];
    if (valueId == null) continue;
    for (final value in raw['values'] as List? ?? const []) {
      if (value is Map && value['valueId'] == valueId &&
          raw['label'] is String && value['label'] is String) {
        labels.add('${raw['label']}: ${value['label']}');
        break;
      }
    }
  }
  if (labels.isNotEmpty) return labels.join(' · ');
  final name = (variant['name'] as String?)?.trim();
  return name == null || name.isEmpty ? 'Variante' : name;
}
