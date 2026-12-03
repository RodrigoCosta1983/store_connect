String? variantImageUrl(String? text) {
  final value = text?.trim();
  if (value == null || value.isEmpty) return null;
  final url = Uri.tryParse(value);
  if (url == null || url.scheme != 'https' || url.host.isEmpty ||
      url.userInfo.isNotEmpty || value.length > 2048) {
    throw const FormatException('Informe uma URL HTTPS válida para a imagem.');
  }
  return value;
}

/// Builds only the existing F10 registration command; never uploads or writes.
Map<String, dynamic> variantRegistrationDraft({
  required String requestId, required String productId,
  required Map<String, dynamic> scope, required String name, required String cod,
  required List<dynamic> definitions, required int basePriceCents,
  int? costCents, String? imageUrl, List<String> categoryIds = const [],
  required List<Map<String, dynamic>> variants,
}) {
  if (name.trim().isEmpty || name.trim().length > 200 || variants.isEmpty || variants.length > 120 ||
      basePriceCents < 0 || categoryIds.length > 10 || categoryIds.toSet().length != categoryIds.length ||
      categoryIds.any((id) => id.isEmpty || id.trim() != id || id.contains('/'))) {
    throw const FormatException('Cadastro de variantes inválido.');
  }
  final photo = variantImageUrl(imageUrl);
  return {
    'schemaVersion': 1, 'requestId': requestId, 'scope': scope, 'productId': productId,
    'product': {'productKind': 'variantParent', 'name': name.trim(),
      if (cod.trim().isNotEmpty) 'cod': cod,
      'attributeDefinitions': definitions,
      if (categoryIds.isNotEmpty) 'categoryIds': List<String>.of(categoryIds)},
    'commercial': {'priceCents': basePriceCents,
      if (costCents != null) 'costCents': costCents,
      if (photo != null) 'imageUrl': photo},
    'variants': variants,
  };
}
