import 'package:intl/intl.dart';

class LabelScope {
  final String projectId, uid, storeId;
  const LabelScope(this.projectId, this.uid, this.storeId);
  bool get isHml =>
      projectId == 'store-connect-hml' && uid.isNotEmpty && storeId.isNotEmpty;
  bool same(LabelScope other) =>
      projectId == other.projectId &&
      uid == other.uid &&
      storeId == other.storeId;
}

String labelCod(Object? value) {
  if (value is! String || value.trim().isEmpty)
    throw const FormatException(
      'Cadastre o COD pelo editor do produto antes de imprimir.',
    );
  final code = value.trim().toUpperCase();
  if (code.length > 40 || code.runes.any((c) => c < 32 || c > 126))
    throw const FormatException(
      'O COD não pode ser representado com segurança em Code 128.',
    );
  return code;
}

/// Text-only internal identifier. Never treat structured QR payloads as actions.
String labelQrCod(Object? raw) {
  final cod = labelCod(raw);
  if (Uri.tryParse(cod)?.hasScheme == true ||
      cod.startsWith('//') ||
      cod.startsWith('WWW.') ||
      cod.startsWith('{') ||
      cod.startsWith('[') ||
      cod.startsWith('<')) {
    throw const FormatException(
      'Use somente o COD interno do produto, sem links ou conteúdo externo.',
    );
  }
  return cod;
}

int labelPriceCents(Object? value) {
  if (value is! num ||
      !value.isFinite ||
      value <= 0 ||
      value * 100 > 9007199254740991)
    throw const FormatException('Preço de venda indisponível ou inválido.');
  final cents = (value * 100).round();
  if ((value * 100 - cents).abs() > 0.00001)
    throw const FormatException('O preço precisa ter até dois decimais.');
  return cents;
}

int labelVariantPrice(
  Map<String, dynamic> parent,
  Map<String, dynamic> variant,
) {
  final policy = variant['priceCents'];
  final Object? price =
      !variant.containsKey('priceCents') ||
          policy is Map && policy['mode'] == 'inherit'
      ? parent['priceCents']
      : policy is Map && policy['mode'] == 'override'
      ? policy['value']
      : null;
  if (price is! int || price <= 0 || price > 9007199254740991)
    throw const FormatException('Preço efetivo da variante indisponível.');
  return price;
}

String labelMoney(int cents) => NumberFormat.currency(
  locale: 'pt_BR',
  symbol: r'R$',
  decimalDigits: 2,
).format(cents / 100);
String _text(Object? raw, String field) {
  if (raw is! String ||
      raw.trim().isEmpty ||
      raw.runes.any((r) => r < 32 || r > 255 || r >= 127 && r < 160))
    throw FormatException(
      '$field ausente ou com caracteres não suportados na etiqueta.',
    );
  return raw.trim();
}

/// Read-only projection. Not a product model, writer or persisted job.
class ProductLabelData {
  final LabelScope scope;
  final String productId, storeName, name, cod, attributes;
  final String? variantId;
  final int priceCents;
  ProductLabelData({
    required this.scope,
    required this.productId,
    required String storeName,
    required String name,
    required Object? cod,
    required this.priceCents,
    this.variantId,
    String attributes = '',
  }) : storeName = _text(storeName, 'Nome da loja'),
       name = _text(name, 'Nome do produto'),
       cod = labelCod(cod),
       attributes = attributes.isEmpty ? '' : _text(attributes, 'Atributos') {
    if (!scope.isHml ||
        productId.isEmpty ||
        variantId != null && variantId!.isEmpty ||
        priceCents <= 0 ||
        priceCents > 9007199254740991)
      throw const FormatException(
        'Identidade HML ou preço da etiqueta inválido.',
      );
  }
  factory ProductLabelData.simple({
    required LabelScope scope,
    required String productId,
    required String storeName,
    required Map<String, dynamic> product,
  }) {
    if (product['isArchived'] == true ||
        product['productKind'] != null && product['productKind'] != 'simple' ||
        product.containsKey('variantId') ||
        product.containsKey('attributeDefinitions'))
      throw const FormatException('Selecione um produto simples ativo.');
    return ProductLabelData(
      scope: scope,
      productId: productId,
      storeName: storeName,
      name: _text(product['name'], 'Nome do produto'),
      cod: product['cod'],
      priceCents: labelPriceCents(product['price']),
    );
  }
  factory ProductLabelData.variant({
    required LabelScope scope,
    required String productId,
    required String variantId,
    required String storeName,
    required Map<String, dynamic> parent,
    required Map<String, dynamic> variant,
    required Map<String, dynamic> parentCommercial,
    required Map<String, dynamic> variantCommercial,
  }) {
    if (parent['productKind'] != 'variantParent' ||
        parent['isArchived'] == true ||
        variant['productId'] != productId ||
        variant['variantSchemaVersion'] != 1 ||
        variant['isArchived'] == true)
      throw const FormatException('Selecione uma variante ativa e válida.');
    final definitions = parent['attributeDefinitions'],
        pairs = variant['attributes'];
    if (definitions is! List ||
        pairs is! List ||
        definitions.isEmpty ||
        pairs.length != definitions.length)
      throw const FormatException('Atributos incompletos da variante.');
    final values = <String, String>{};
    for (final raw in pairs) {
      if (raw is! Map ||
          raw['attributeId'] is! String ||
          raw['valueId'] is! String ||
          values.containsKey(raw['attributeId']))
        throw const FormatException('Atributos da variante inválidos.');
      values[raw['attributeId'] as String] = raw['valueId'] as String;
    }
    final labels = <String>[];
    for (final raw in definitions) {
      if (raw is! Map || raw['values'] is! List)
        throw const FormatException('Definição de atributos inválida.');
      final matches = (raw['values'] as List)
          .whereType<Map>()
          .where((v) => v['valueId'] == values[raw['attributeId']])
          .toList();
      if (matches.length != 1)
        throw const FormatException('Valor de atributo desconhecido.');
      labels.add(
        '${_text(raw['label'], 'Atributo')}: ${_text(matches.single['label'], 'Valor')}',
      );
    }
    return ProductLabelData(
      scope: scope,
      productId: productId,
      variantId: variantId,
      storeName: storeName,
      name: _text(parent['name'], 'Nome do produto'),
      cod: variant['cod'],
      priceCents: labelVariantPrice(parentCommercial, variantCommercial),
      attributes: labels.join(' · '),
    );
  }
}
