import 'product_label_data.dart';

class CodCandidate {
  final String productId;
  final String? variantId;
  final String cod;
  final bool archived, valid, parent;
  const CodCandidate({
    required this.productId,
    required this.cod,
    this.variantId,
    this.archived = false,
    this.valid = true,
    this.parent = false,
  });
  String get key => '$productId/${variantId ?? ''}';
}

/// Only complete online scoped observations can replace a generation.
class ProductCodeLookup {
  final LabelScope scope;
  List<CodCandidate> _rows = const [];
  int _revision = 0;
  bool _ready = false;
  ProductCodeLookup(this.scope);
  int get revision => _revision;
  bool get ready => _ready;
  void invalidate() {
    _ready = false;
    _revision++;
  }

  void replace({
    required LabelScope sourceScope,
    required List<CodCandidate> rows,
    required bool complete,
    required bool fromServer,
    required bool pendingWrites,
  }) {
    invalidate();
    if (!scope.isHml ||
        !scope.same(sourceScope) ||
        !complete ||
        !fromServer ||
        pendingWrites)
      return;
    final identities = <String>{};
    if (rows.any((r) => !identities.add(r.key))) return;
    _rows = List.unmodifiable(rows);
    _ready = true;
  }

  /// One authoritative response, never a partial catalogue used as a full index.
  void acceptVerified(CodCandidate candidate, LabelScope currentScope) {
    invalidate();
    if (!scope.isHml || !scope.same(currentScope)) return;
    _rows = List.unmodifiable([candidate]);
    _ready = true;
  }

  CodCandidate resolve(String input, LabelScope currentScope) {
    if (!_ready || !scope.same(currentScope))
      throw const FormatException(
        'O catálogo por COD não está completo e atualizado. Aguarde uma leitura online.',
      );
    final cod = labelCod(input);
    final matches = _rows
        .where((r) => r.cod.trim().toUpperCase() == cod)
        .toList();
    if (matches.isEmpty)
      throw const FormatException(
        'COD atual não encontrado. Códigos antigos e barcode de fabricante não são usados como alternativa.',
      );
    if (matches.length != 1)
      throw const FormatException(
        'COD duplicado. Nenhum item foi selecionado.',
      );
    final result = matches.single;
    if (!result.valid || result.archived || result.parent)
      throw const FormatException(
        'O COD pertence a um item arquivado, inválido ou produto pai. Selecione a variante.',
      );
    return result;
  }

  void requireUnchanged(int generation, LabelScope currentScope) {
    if (!_ready || generation != _revision || !scope.same(currentScope))
      throw const FormatException(
        'O catálogo ou a sessão mudou. Leia o COD novamente.',
      );
  }
}
