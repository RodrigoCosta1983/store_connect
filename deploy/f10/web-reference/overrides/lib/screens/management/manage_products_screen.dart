import '../../services/variant_catalog_summary.dart';
import '../../widgets/variant_catalog_summary_builder.dart';
import '../../services/variant_registration_draft.dart';
import '../../services/web_product_photo.dart';
import 'package:store_connect/services/product_update_service.dart';
import 'package:store_connect/services/product_update_confirmation.dart';
import 'package:store_connect/services/product_cod_service.dart';
import 'package:store_connect/widgets/product_category_groups.dart';
import 'package:store_connect/firebase/app_environment.dart';
import 'package:store_connect/services/product_cadastral_edit.dart';
import 'package:store_connect/widgets/product_cadastral_edit_dialog.dart';
import 'package:store_connect/widgets/product_stock_edit_dialog.dart';
import 'package:store_connect/services/product_variants_form_draft.dart';
import 'package:store_connect/services/product_variants_read_state.dart';
import 'package:store_connect/widgets/product_variants_form.dart';
import 'package:store_connect/services/variant_product_registration.dart';
import 'package:store_connect/widgets/variant_product_management_dialog.dart';
// ============================================================================
// ARQUIVO: manage_products_screen.dart
// ============================================================================
//
// OBJETIVO:
// Gerenciar o cadastro, edição, arquivamento e visualização dos produtos da loja.
//
// PRINCIPAIS RESPONSABILIDADES:
// - Cadastrar e editar produtos.
// - Arquivar produtos sem exclusão física, preservando histórico e referências.
// - Controlar quantidade manual ou por lotes.
// - Gerenciar validade dos lotes.
// - Fazer upload da imagem do produto.
// - Vincular categoria.
// - Controlar estoque mínimo.
// - Exibir dados fiscais exclusivamente para lojas Business.
// - Salvar NCM, CFOP, origem, unidade, CEST e tributação no mapa "fiscal".
// - Salvar os códigos IBS/CBS exigidos pela Reforma Tributária, sem assumir
//   códigos padrão que dependam do enquadramento fiscal do produto.
//
// REGRAS DE PLANO:
// - PRO/TRIAL:
//   utiliza somente os dados comerciais e de estoque.
// - BUSINESS ATIVO:
//   libera também os campos fiscais do produto.
//
// FIRESTORE:
// stores/{storeId}/products/{productId}
//
// ESTRUTURA FISCAL:
// fiscal: {
//   ncm,
//   origem,
//   cfop,
//   unidade,
//   cest,
//   icmsSituacaoTributaria,
//   pisSituacaoTributaria,
//   cofinsSituacaoTributaria,
//   ibsCbsSituacaoTributaria,
//   ibsCbsClassificacaoTributaria,
//   updatedAt
// }
//
// CUIDADOS EM FUTURAS ALTERAÇÕES:
// - Não apagar dados fiscais quando houver downgrade Business -> PRO.
// - Não quebrar a sincronização entre lotes e quantidade total.
// - Dados fiscais serão utilizados posteriormente na emissão da NFC-e.
// - O cadastro/edição comercial NÃO deve ser bloqueado por dados fiscais
//   ainda incompletos. A Cloud Function emitirNfce faz a validação fiscal
//   obrigatória antes de qualquer tentativa de emissão.
// - Produtos arquivados permanecem no Firestore e não são exibidos nesta tela.
// - O arquivamento crítico é autorizado somente para admin e executado no backend.
//
// ============================================================================

// lib/screens/management/manage_products_screen.dart

import 'dart:async';
import 'widgets/catalog_dynamic_section_card.dart';
import 'widgets/catalog_preview_button.dart';
import 'widgets/catalog_configuration_dialog.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../services/simple_product_callable.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:store_connect/providers/user_role_provider.dart';
import 'package:store_connect/widgets/dynamic_background.dart';
import 'package:store_connect/screens/fiscal/widgets/ncm_search_dialog.dart';

import 'package:store_connect/screens/products/import/product_import_screen.dart';
import 'package:store_connect/screens/management/archived_products_screen.dart';
import 'package:store_connect/screens/management/widgets/catalog_created_dialog.dart';

// ============================================================================
// DIÁLOGO DE CADASTRO / EDIÇÃO DE PRODUTO
// ============================================================================

class _ProductDialogState extends State<ProductRegistrationDialog> {
  Map<String, dynamic>? _originalProductStock;
  final _formKey = GlobalKey<FormState>();
  late final ProductVariantsFormDraft _variants;
  VariantProductRegistration? _variantRegistration;
  Map<String, dynamic>? _variantPending;
  Map<String, dynamic>? _variantSaved;
  String? _variantError;
  bool _variantOpening = false;
  bool _variantOpened = false;
  final _variantCostController = TextEditingController();

  // ==========================================================================
  // DADOS COMERCIAIS DO PRODUTO
  // ==========================================================================

  final _nameController = TextEditingController();
  final _codController = TextEditingController();
  final _priceController = TextEditingController();

  // Quantidade total.
  //
  // Se existirem lotes, este campo passa a ser somente leitura
  // e recebe automaticamente a soma dos lotes.
  final _quantidadeController = TextEditingController();

  final _loteQuantidadeController = TextEditingController();
  final _minimumStockController = TextEditingController();

  // ==========================================================================
  // DADOS FISCAIS - EXCLUSIVOS BUSINESS
  // ==========================================================================

  final _ncmController = TextEditingController();
  final _cfopController = TextEditingController();
  final _cestController = TextEditingController();

  // Reforma Tributária 2026:
  // campos obrigatórios no item fiscal da Focus NFe.
  //
  // Não definimos valor padrão porque CST IBS/CBS e cClassTrib dependem
  // da tributação real do produto/operação e devem ser confirmados pelo
  // responsável fiscal/contador.
  final _ibsCbsSituacaoTributariaController = TextEditingController();
  final _ibsCbsClassificacaoTributariaController = TextEditingController();

  // Origem padrão: mercadoria nacional.
  String _selectedOrigem = '0';

  // Unidade comercial padrão.
  String _selectedUnidade = 'UN';

  // Tributação padrão apenas para facilitar testes em homologação.
  // Em produção, os códigos devem ser confirmados com o contador.
  String _selectedIcmsSituacaoTributaria = '102';
  String _selectedPisSituacaoTributaria = '49';
  String _selectedCofinsSituacaoTributaria = '49';

  // ==========================================================================
  // ESTADO
  // ==========================================================================

  bool _isLoading = false;

  File? _selectedImageFile;
  Uint8List? _selectedImageBytes;
  final _variantParentPhoto = WebProductPhoto();
  String? _variantDraftProductId, _variantDraftRequestId;
  String? _existingImageUrl;

  // Estado local da tentativa de criacao/edicao.
  //
  // requestId permanece estavel enquanto este dialogo estiver aberto.
  // O URL da imagem enviada tambem e reutilizado em retry da mesma
  // selecao, evitando mudar o requestHash apos resposta ambigua.
  String? _createProductRequestId;
  String? _updateProductRequestId;
  String? _pendingProductImageUrl;
  Object? _pendingProductImageSource;

  List<Map<String, dynamic>> _lotes = [];

  DateTime? _dataValidadeSelecionada;

  List<String> _selectedCategoryIds = <String>[];

  // Estado taxonomico observado quando a edicao foi aberta.
  //
  // O mapa preserva exatamente presenca/ausencia de categoryIds,
  // categoryId e categoryName para o controle otimista do backend.
  Map<String, dynamic> _originalExpectedTaxonomy = <String, dynamic>{};

  // Estado efetivo usado somente para detectar se o usuario alterou
  // as categorias nesta UI multi-categoria.
  List<String> _originalEffectiveCategoryIds = <String>[];

  // Apenas taxonomia canonica estruturalmente invalida fica bloqueada.
  // Arrays validos com 0..10 IDs sao editaveis nesta UI multi-categoria.
  bool _categoryEditingLocked = false;

  bool get _isEditing => widget.product != null;

  // ==========================================================================
  // ORIGENS DE MERCADORIA
  //
  // Deixamos os códigos explícitos para que depois possam ser usados
  // diretamente na montagem da NFC-e.
  // ==========================================================================

  static const Map<String, String> _origens = {
    '0': '0 - Nacional',
    '1': '1 - Estrangeira - Importação direta',
    '2': '2 - Estrangeira - Adquirida no mercado interno',
    '3': '3 - Nacional, conteúdo de importação superior a 40%',
    '4': '4 - Nacional, processos produtivos básicos',
    '5': '5 - Nacional, conteúdo de importação até 40%',
    '6': '6 - Estrangeira - Importação direta sem similar nacional',
    '7': '7 - Estrangeira - Mercado interno sem similar nacional',
    '8': '8 - Nacional, conteúdo de importação superior a 70%',
  };

  // ==========================================================================
  // UNIDADES COMERCIAIS MAIS COMUNS
  //
  // Podemos aumentar esta lista futuramente.
  // ==========================================================================

  static const Map<String, String> _unidades = {
    'UN': 'UN - Unidade',
    'PC': 'PC - Peça',
    'PAR': 'PAR - Par',
    'KIT': 'KIT - Kit',
    'CX': 'CX - Caixa',
    'PCT': 'PCT - Pacote',
    'KG': 'KG - Quilograma',
    'G': 'G - Grama',
    'M': 'M - Metro',
    'M2': 'M² - Metro quadrado',
    'LT': 'LT - Litro',
    'ML': 'ML - Mililitro',
  };

  static const Map<String, String> _icmsSituacoes = {
    '101': '101 - Tributada com permissão de crédito',
    '102': '102 - Tributada sem permissão de crédito',
    '103': '103 - Isenção para faixa de receita bruta',
    '201': '201 - Com crédito e com ST',
    '202': '202 - Sem crédito e com ST',
    '203': '203 - Isenção e com ST',
    '300': '300 - Imune',
    '400': '400 - Não tributada',
    '500': '500 - ICMS cobrado anteriormente por ST',
    '900': '900 - Outros',
  };

  static const Map<String, String> _pisCofinsSituacoes = {
    '01': '01 - Operação tributável com alíquota básica',
    '02': '02 - Operação tributável com alíquota diferenciada',
    '03': '03 - Operação tributável por unidade de medida',
    '04': '04 - Operação monofásica - alíquota zero',
    '05': '05 - Operação por substituição tributária',
    '06': '06 - Operação tributável - alíquota zero',
    '07': '07 - Operação isenta',
    '08': '08 - Operação sem incidência',
    '09': '09 - Operação com suspensão',
    '49': '49 - Outras operações de saída',
    '99': '99 - Outras operações',
  };

  // ============================================================================
  // ABRE A PESQUISA DE NCM
  // ============================================================================
  //
  // OBJETIVO:
  // - Abrir o diálogo de pesquisa.
  // - Consultar a Cloud Function "searchNcm".
  // - Receber resultados da base NCM sincronizada.
  // - Preencher o campo NCM após a seleção.
  //
  // FLUXO:
  // Produto Business
  //      ↓
  // Pesquisar NCM
  //      ↓
  // searchNcm
  //      ↓
  // Firestore / coleção ncm
  //      ↓
  // Usuário seleciona
  //      ↓
  // Campo NCM preenchido
  //
  // ============================================================================

  // ============================================================================
  // ABRE A PESQUISA DE NCM
  // ============================================================================
  //
  // OBJETIVO:
  // - Abrir o diálogo de pesquisa.
  // - Consultar a Cloud Function "searchNcm".
  // - Receber resultados da base NCM sincronizada.
  // - Preencher o campo NCM após a seleção.
  //
  // FLUXO:
  // Produto Business
  //      ↓
  // Pesquisar NCM
  //      ↓
  // searchNcm
  //      ↓
  // Firestore / coleção ncm
  //      ↓
  // Usuário seleciona
  //      ↓
  // Campo NCM preenchido
  //
  // ============================================================================

  Future<void> _openNcmSearch() async {
    final result = await showDialog<NcmSearchResult>(
      context: context,
      builder: (ctx) => NcmSearchDialog(
        // Abre inicialmente com o nome do produto.
        initialQuery: _nameController.text.trim(),

        onSearch: (query) async {
          try {
            final callable = FirebaseFunctions.instance.httpsCallable(
              'searchNcm',
            );

            final response = await callable.call({
              'storeId': widget.storeId,
              'query': query,
              'limit': 20,
            });

            final data = Map<String, dynamic>.from(response.data);

            final rawResults = data['results'];

            if (rawResults is! List) {
              return <NcmSearchResult>[];
            }

            return rawResults
                .map((item) {
                  final map = Map<String, dynamic>.from(item as Map);

                  return NcmSearchResult(
                    codigo: map['codigo']?.toString() ?? '',
                    descricao: map['descricao']?.toString() ?? '',
                  );
                })
                .where((item) => item.codigo.isNotEmpty)
                .toList();
          } on FirebaseFunctionsException catch (e) {
            debugPrint('=== ❌ ERRO SEARCH NCM ===');
            debugPrint('Código: ${e.code}');
            debugPrint('Mensagem: ${e.message}');
            debugPrint('Detalhes: ${e.details}');
            debugPrint('=========================');

            rethrow;
          } catch (e) {
            debugPrint('Erro inesperado na busca NCM: $e');

            rethrow;
          }
        },
      ),
    );

    // Usuário fechou sem selecionar.
    if (result == null) {
      return;
    }

    setState(() {
      _ncmController.text = result.codigo;
    });
  }

  // ==========================================================================
  // INIT
  // ==========================================================================

  @override
  void initState() {
    super.initState();
    final initial = widget.product?.data() as Map<String, dynamic>? ?? {};
    _variants = ProductVariantsFormDraft(
      existingProduct: _isEditing,
      existingVariantParent: hasVariantProductMetadata(initial),
      definitions: initial['attributeDefinitions'] is List
          ? (initial['attributeDefinitions'] as List).whereType<Map>()
              .map((d) => Map<String, dynamic>.from(d)).toList()
          : const [],
    );
    if (_variants.existingVariantParent) unawaited(_openVariantRegistration());

    if (_isEditing) {
      final productData = widget.product!.data() as Map<String, dynamic>;
      _originalProductStock = {
        'quantidade': productData['quantidade'],
        'lotes': (productData['lotes'] as List? ?? const [])
            .map((lot) => Map<String, dynamic>.from(lot as Map))
            .toList(),
      };

      // ======================================================================
      // 1. DADOS PRINCIPAIS
      // ======================================================================

      _nameController.text = productData['name'] ?? '';
      _codController.text = normalizeProductCod(productData['cod'] as String?);

      _priceController.text = productData['price']?.toString() ?? '';

      _minimumStockController.text = (productData['minimumStock'] ?? 0)
          .toString();

      // ======================================================================
      // 2. IMAGEM
      // ======================================================================

      if (productData.containsKey('imageUrl')) {
        _existingImageUrl = productData['imageUrl'];
      }

      // ======================================================================
      // 3. CATEGORIA
      // ======================================================================

      // Captura exatamente o estado visto pelo cliente.
      _originalExpectedTaxonomy = <String, dynamic>{};

      for (final field in <String>[
        'categoryIds',
        'categoryId',
        'categoryName',
      ]) {
        if (productData.containsKey(field)) {
          _originalExpectedTaxonomy[field] = productData[field];
        }
      }

      _originalEffectiveCategoryIds = <String>[];
      _categoryEditingLocked = false;
      _selectedCategoryIds = <String>[];

      // categoryIds presente e sempre canonico para leitura.
      // Nao fazemos fallback para categoryId se o array existir.
      if (productData.containsKey('categoryIds')) {
        final rawCategoryIds = productData['categoryIds'];

        if (rawCategoryIds is List) {
          final parsedCategoryIds = <String>[];
          final seenCategoryIds = <String>{};

          bool validCategoryIds = rawCategoryIds.length <= 10;

          for (final rawId in rawCategoryIds) {
            if (rawId is! String ||
                rawId.isEmpty ||
                rawId.trim() != rawId ||
                rawId.contains('/') ||
                !seenCategoryIds.add(rawId)) {
              validCategoryIds = false;
              break;
            }

            parsedCategoryIds.add(rawId);
          }

          if (validCategoryIds) {
            _originalEffectiveCategoryIds = List<String>.from(
              parsedCategoryIds,
            );

            _selectedCategoryIds = List<String>.from(parsedCategoryIds);
          } else {
            // Taxonomia canonica malformada nao e reparada silenciosamente.
            _categoryEditingLocked = true;
          }
        } else {
          // categoryIds presente com tipo invalido continua sendo autoridade;
          // nao fazemos fallback para o singular legado.
          _categoryEditingLocked = true;
        }
      } else {
        // Produto legado: somente na ausencia de categoryIds usamos categoryId.
        final legacyCategoryId = productData['categoryId'];

        if (legacyCategoryId is String &&
            legacyCategoryId.isNotEmpty &&
            legacyCategoryId.trim() == legacyCategoryId &&
            !legacyCategoryId.contains('/')) {
          _originalEffectiveCategoryIds = <String>[legacyCategoryId];

          _selectedCategoryIds = <String>[legacyCategoryId];
        }
      }

      // ======================================================================
      // 4. LOTES
      // ======================================================================

      if (productData.containsKey('lotes') && productData['lotes'] is List) {
        final rawLotes = productData['lotes'] as List;

        _lotes = rawLotes
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      } else {
        _lotes = [];
      }

      // ======================================================================
      // 5. QUANTIDADE
      //
      // Sem lote:
      // usa a quantidade armazenada.
      //
      // Com lote:
      // usa a soma matemática dos lotes.
      // ======================================================================

      if (_lotes.isEmpty) {
        _quantidadeController.text = (productData['quantidade'] ?? 0)
            .toString();
      } else {
        _sincronizarTotalManual();
      }

      // ======================================================================
      // 6. DADOS FISCAIS
      //
      // Só precisamos carregar se o produto já possuir o mapa fiscal.
      //
      // Mesmo que a loja tenha voltado temporariamente para PRO,
      // esses dados permanecem guardados no Firestore.
      // ======================================================================

      final rawFiscal = productData['fiscal'];

      if (rawFiscal is Map) {
        final fiscal = Map<String, dynamic>.from(rawFiscal);

        _ncmController.text = fiscal['ncm']?.toString() ?? '';

        _cfopController.text = fiscal['cfop']?.toString() ?? '';

        _cestController.text = fiscal['cest']?.toString() ?? '';

        final origem = fiscal['origem']?.toString();

        if (origem != null && _origens.containsKey(origem)) {
          _selectedOrigem = origem;
        }

        final unidade = fiscal['unidade']?.toString();

        if (unidade != null && _unidades.containsKey(unidade)) {
          _selectedUnidade = unidade;
        }

        final icmsSituacao = fiscal['icmsSituacaoTributaria']?.toString();
        if (icmsSituacao != null && _icmsSituacoes.containsKey(icmsSituacao)) {
          _selectedIcmsSituacaoTributaria = icmsSituacao;
        }

        final pisSituacao = fiscal['pisSituacaoTributaria']?.toString();
        if (pisSituacao != null &&
            _pisCofinsSituacoes.containsKey(pisSituacao)) {
          _selectedPisSituacaoTributaria = pisSituacao;
        }

        final cofinsSituacao = fiscal['cofinsSituacaoTributaria']?.toString();
        if (cofinsSituacao != null &&
            _pisCofinsSituacoes.containsKey(cofinsSituacao)) {
          _selectedCofinsSituacaoTributaria = cofinsSituacao;
        }

        _ibsCbsSituacaoTributariaController.text =
            fiscal['ibsCbsSituacaoTributaria']?.toString() ?? '';

        _ibsCbsClassificacaoTributariaController.text =
            fiscal['ibsCbsClassificacaoTributaria']?.toString() ?? '';
      }
    }
  }

  // ==========================================================================
  // SINCRONIZA QUANTIDADE TOTAL
  // ==========================================================================

  void _sincronizarTotalManual() {
    final somaLotes = _lotes.fold<int>(
      0,
      (sum, item) => sum + ((item['quantidade'] as num?)?.toInt() ?? 0),
    );

    _quantidadeController.text = somaLotes.toString();
  }

  // ==========================================================================
  // DISPOSE
  // ==========================================================================

  @override
  void dispose() {
    _variantCostController.dispose();
    if (_variantRegistration != null) unawaited(_variantRegistration!.close());
    _variants.dispose();
    _nameController.dispose();
    _codController.dispose();
    _priceController.dispose();
    _quantidadeController.dispose();
    _loteQuantidadeController.dispose();
    _minimumStockController.dispose();

    // Dados fiscais
    _ncmController.dispose();
    _cfopController.dispose();
    _cestController.dispose();
    _ibsCbsSituacaoTributariaController.dispose();
    _ibsCbsClassificacaoTributariaController.dispose();

    super.dispose();
  }

  // ==========================================================================
  // SELECIONAR DATA DO LOTE
  // ==========================================================================

  Future<void> _selecionarData(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2035),
    );

    if (picked != null && picked != _dataValidadeSelecionada) {
      setState(() {
        _dataValidadeSelecionada = picked;
      });
    }
  }

  // ==========================================================================
  // SELECIONAR IMAGEM
  // ==========================================================================

  Future<void> _pickImage() async {
    final pickedImage = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
      maxWidth: 600,
    );

    if (pickedImage == null) return;

    if (kIsWeb) {
      _selectedImageBytes = await pickedImage.readAsBytes();

      _selectedImageFile = null;
    } else {
      _selectedImageFile = File(pickedImage.path);

      _selectedImageBytes = null;
    }

    if (mounted) {
      setState(() {});
    }
  }

  // ==========================================================================
  // SALVAR PRODUTO
  // ==========================================================================

  Future<void> _openVariantRegistration() async {
    if (_variantOpening) return;
    setState(() { _variantOpening = true; _variantError = null; _variantSaved = null; });
    try {
      final access = _variantRegistration ?? await
        (widget.variantRegistrationFactory ?? VariantProductRegistration.open)(widget.storeId);
      if (!mounted) { await access.close(); return; }
      _variantRegistration = access;
      final pending = await access.pending();
      final saved = _variants.existingVariantParent ? await access.list(widget.product!.id) : null;
      if (mounted) setState(() { _variantPending = pending; _variantSaved = saved; _variantOpened = true; });
    } catch (e) {
      if (mounted) setState(() => _variantError = 'Não foi possível confirmar o cadastro F10: $e');
    } finally {
      if (mounted) setState(() => _variantOpening = false);
    }
  }

  Future<void> _saveVariantProduct() async {
    if (!_variantOpened || _variantRegistration == null || _variants.existingProduct) return;
    setState(() { _isLoading = true; _variantError = null; });
    try {
      final access = _variantRegistration!;
      if (_variantPending == null) {
        if (_nameController.text.trim().isEmpty || _nameController.text.trim().length > 200 ||
            _variants.entries.isEmpty || _variants.entries.length > 120 || _variants.dataError != null) {
          throw const FormatException('Informe nome com até 200 caracteres e de 1 a 120 variantes completas por cadastro.');
        }
        final codError = validateProductCod(_codController.text);
        if (codError != null) throw FormatException(codError);
        final basePrice = variantMoneyCents(_priceController.text);
        final productId = _variantDraftProductId ??= newVariantRegistrationId();
        final requestId = _variantDraftRequestId ??= newVariantRegistrationId();
        final photoBytes = kIsWeb ? _selectedImageBytes : null;
        final command = variantRegistrationDraft(
          productId: productId, requestId: requestId, scope: access.scope,
          name: _nameController.text, cod: _codController.text,
          definitions: _variants.definitions, basePriceCents: basePrice,
          costCents: _variantCostController.text.trim().isEmpty ? null : variantMoneyCents(_variantCostController.text),
          imageUrl: _existingImageUrl, categoryIds: _selectedCategoryIds,
          variants: [for (final entry in _variants.entries) entry.registration],
        );
        _variantPending = await access.prepare(command,
          variantPhotos: {for (final entry in _variants.entries)
            if (entry.photo != null) entry.variantId: () => uploadStoreProductPhoto(
              widget.storeId, entry.photo!, [productId, entry.variantId].join('-'))},
          resolveParentPhoto: photoBytes == null ? null :
          () => _variantParentPhoto.resolve(photoBytes,
            newPath: (extension) => 'product_images/${widget.storeId}/$productId.$extension',
            upload: (path, bytes, contentType) => FirebaseStorage.instance.ref(path)
              .putData(bytes, SettableMetadata(contentType: contentType)),
            downloadUrl: (path) => FirebaseStorage.instance.ref(path).getDownloadURL(),
            errorCode: (error) => error is FirebaseException ? error.code : 'unknown'));
      }
      final result = await access.synchronize();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Produto e ${(result['variantIds'] as List).length} variantes confirmados pelo servidor.')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      Map<String, dynamic>? pending = _variantPending;
      try { pending = await _variantRegistration!.pending(); } catch (_) {
        // Storage failure must still be visible; never fall through to V1.
      }
      if (mounted) setState(() { _variantPending = pending; _variantError = '$e'; });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _variantOperationalStatus() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (_variantOpening) const LinearProgressIndicator(),
    if (_variantError != null) Text(_variantError!, key: const ValueKey('variant-registration-error')),
    if (_variantError != null || !_variantOpened) TextButton(
      onPressed: _variantOpening || _isLoading ? null : _openVariantRegistration,
      child: const Text('Tentar leitura F10 novamente')),
    if (_variantPending != null && !_variants.existingProduct) ...[
      Text('Cadastro preservado: ${_variantPending!['command']['product']['name']}. '
        'Estado: ${_variantPending!['status']}. Salvar recupera a intenção original; alterações do formulário não serão enviadas.'),
      if (_variantPending!['status'] == 'rejected') TextButton(onPressed: _isLoading ? null : () async {
        await _variantRegistration!.abandonRejected();
        if (mounted) setState(() { _variantPending = null; _variantDraftRequestId = null; });
      }, child: const Text('Encerrar cadastro rejeitado e preparar outro')),
    ],
    if (_variants.existingProduct) ...[
      const Text('Produto pai sem venda direta. Cadastro e estoque são operações independentes.'),
      TextButton(onPressed: _isLoading ? null : () => showDialog<void>(context: context,
        builder: (_) => VariantProductManagementDialog(storeId: widget.storeId, productId: widget.product!.id)),
        child: const Text('Gerenciar pai e variantes')),
      if (_variantSaved != null) TextButton(onPressed: _variantOpening ? null : _openVariantRegistration,
        child: const Text('Atualizar variantes')),
      if (_variantSaved != null) ...[
        Text('Leitura confirmada pelo servidor: ${(_variantSaved!['variants'] as List).length} variantes.'),
        for (final row in _variantSaved!['variants'] as List) Builder(builder: (context) {
          final data = row['data'] as Map;
          final config = row['commercial']['configuration'] as Map;
          final parent = _variantSaved!['parent']['commercial']['configuration'] as Map;
          dynamic inherited(String key) {
            if (config.containsKey(key) && config[key] == null) return null;
            final policy = config[key] as Map?;
            return policy?['mode'] == 'override' ? policy!['value'] : parent[key];
          }
          final price = inherited('priceCents');
          final cost = inherited('costCents');
          final money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
          final lots = (data['lotes'] as List).map((lot) {
            final time = lot['validade'] as Map;
            final date = DateTime.fromMillisecondsSinceEpoch(int.parse(time['seconds'] as String) * 1000);
            return '${lot['quantidade']} un. · validade ${DateFormat('dd/MM/yyyy').format(date)}';
          }).join('\n');
          final defs = _variantSaved!['parent']['data']['attributeDefinitions'] as List;
          final labels = (data['attributes'] as List).map((p) {
            final d = defs.firstWhere((d) => d['attributeId'] == p['attributeId']);
            final v = (d['values'] as List).firstWhere((v) => v['valueId'] == p['valueId']);
            return '${d['label']}: ${v['label']}';
          }).join(' · ');
          return ListTile(key: ValueKey('persisted-variant-${row['identity']['variantId']}'),
            title: Text(data['name'] as String? ?? labels),
            subtitle: Text('${data['name'] == null ? '' : '$labels\n'}COD: ${data['cod'] ?? 'Não informado'}'
              '\nPreço: ${price == null ? 'Indisponível' : money.format(price / 100)} · Estoque: ${data['quantidade']}'
              '\nCusto: ${cost == null ? 'Não informado' : money.format(cost / 100)}'
              '\nEstoque mínimo: ${config['minimumStock'] ?? 'Não informado'}'
              '\nLotes: ${(data['lotes'] as List).length} · ${data['isArchived'] == true ? 'Arquivada' : 'Ativa'}'
              '${lots.isEmpty ? '' : '\n$lots'}'));
        }),
      ],
    ],
  ]);

  Future<void> _saveProduct() async {
    if (_isLoading) return;
    if (_variants.blocksLegacySave) {
      if (!_variants.existingProduct) await _saveVariantProduct();
      return;
    }
    if (!_formKey.currentState!.validate()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Revise os campos destacados antes de salvar o produto.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }

      return;
    }

    if (widget.storeId.isEmpty) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    // =========================================================================
    // DADOS COMERCIAIS
    // =========================================================================

    final String name = _nameController.text.trim();
    final cod = normalizeProductCod(_codController.text);

    final double price = double.parse(
      _priceController.text.replaceAll(',', '.'),
    );

    final int minimumStock = int.tryParse(_minimumStockController.text) ?? 0;

    final String oldImageUrl = _existingImageUrl ?? '';

    String imageUrl = oldImageUrl;

    try {
      // Once sent, the backend must see the stable requestId before any COD
      // pre-check: a lost response may already have reserved this very COD.
      if (_createProductRequestId == null && _updateProductRequestId == null &&
          await ProductCodService(FirebaseFirestore.instance).isInUse(
        widget.storeId, cod, excludingId: widget.product?.id,
      )) {
        throw FirebaseFunctionsException(
          code: 'already-exists',
          message: 'Este COD já está sendo usado por outro produto.',
          details: {'reason': 'duplicate-product-cod'},
        );
      }
      // =======================================================================
      // TAXONOMIA DA EDICAO
      //
      // A taxonomia e tratada pelo backend antes do update comercial.
      // Se houver conflito otimista, nenhum campo comercial e gravado.
      //
      // Se esta chamada tiver sucesso e o update comercial falhar depois,
      // o retry continua seguro: o backend reconhece o estado ja desejado.
      // =======================================================================

      if (_isEditing && !_categoryEditingLocked) {
        final desiredCategoryIds = List<String>.from(_selectedCategoryIds);

        final bool taxonomyChanged =
            desiredCategoryIds.length != _originalEffectiveCategoryIds.length ||
            desiredCategoryIds.asMap().entries.any(
              (entry) =>
                  _originalEffectiveCategoryIds[entry.key] != entry.value,
            );

        if (taxonomyChanged) {
          final taxonomyCallable = FirebaseFunctions.instance.httpsCallable(
            'setProductCategories',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
          );

          final taxonomyResult = await taxonomyCallable.call(<String, dynamic>{
            'productId': widget.product!.id,
            'categoryIds': desiredCategoryIds,
            'expectedTaxonomy': Map<String, dynamic>.from(
              _originalExpectedTaxonomy,
            ),
          });

          final taxonomyResultRaw = taxonomyResult.data;

          if (taxonomyResultRaw is! Map) {
            throw StateError('Resposta invalida ao atualizar categorias.');
          }

          final taxonomyResultData = Map<String, dynamic>.from(
            taxonomyResultRaw,
          );

          if (taxonomyResultData['success'] != true) {
            throw StateError('Resposta incompleta ao atualizar categorias.');
          }
        }
      }

      // =======================================================================
      // 1. UPLOAD DA IMAGEM
      //
      // Se a mesma selecao ja foi enviada antes de uma resposta
      // ambigua da callable, reutilizamos o mesmo URL no retry.
      // =======================================================================

      final bool hasSelectedImage =
          _selectedImageFile != null || _selectedImageBytes != null;

      if (hasSelectedImage) {
        final Object? currentImageSource = kIsWeb
            ? _selectedImageBytes
            : _selectedImageFile;

        final bool reusePendingProductImage =
            _pendingProductImageUrl != null &&
            identical(_pendingProductImageSource, currentImageSource);

        if (reusePendingProductImage) {
          imageUrl = _pendingProductImageUrl!;
        } else {
          final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';

          final path = 'product_images/${widget.storeId}/$fileName';

          final ref = FirebaseStorage.instance.ref(path);

          final metadata = SettableMetadata(contentType: 'image/jpeg');

          final TaskSnapshot snapshot = kIsWeb
              ? await ref.putData(_selectedImageBytes!, metadata)
              : await ref.putFile(_selectedImageFile!, metadata);

          imageUrl = await snapshot.ref.getDownloadURL();

          _pendingProductImageSource = currentImageSource;
          _pendingProductImageUrl = imageUrl;
        }
      }

      // =======================================================================
      // 2. FILTRA LOTES SEM SALDO
      // =======================================================================

      final lotesFiltrados = _lotes
          .where((lote) => ((lote['quantidade'] as num?)?.toInt() ?? 0) > 0)
          .toList();

      // =======================================================================
      // 3. CALCULA QUANTIDADE FINAL
      // =======================================================================

      final int manualQuantidade =
          int.tryParse(_quantidadeController.text) ?? 0;

      final int somaLotes = lotesFiltrados.fold<int>(
        0,
        (sum, item) => sum + ((item['quantidade'] as num?)?.toInt() ?? 0),
      );

      final int finalQuantidade = _lotes.isEmpty ? manualQuantidade : somaLotes;

      // =======================================================================
      // 4. DADOS COMERCIAIS PARA EDICAO AUTORITATIVA
      // Campos derivados e timestamps sao gerados pelo backend.
      // =======================================================================

      final Map<String, dynamic> productData = {
        'name': name,
        'name_lowercase': name.toLowerCase(),
        'cod': cod,
        'price': price,
        'lotes': lotesFiltrados,
        'quantidade': finalQuantidade,
        'minimumStock': minimumStock,
        'imageUrl': imageUrl,
      };

      // =======================================================================
      // 5. DADOS FISCAIS
      //
      // Para criacao, fiscal.updatedAt NAO e enviado: o backend o gera.
      // Para edicao, preservamos o comportamento atual.
      // =======================================================================

      Map<String, dynamic>? createFiscalData;

      if (widget.isBusiness) {
        final ncm = _ncmController.text.replaceAll(RegExp(r'\D'), '');

        final cfop = _cfopController.text.replaceAll(RegExp(r'\D'), '');

        final cest = _cestController.text.replaceAll(RegExp(r'\D'), '');

        final ibsCbsSituacaoTributaria = _ibsCbsSituacaoTributariaController
            .text
            .replaceAll(RegExp(r'\D'), '');

        final ibsCbsClassificacaoTributaria =
            _ibsCbsClassificacaoTributariaController.text.replaceAll(
              RegExp(r'\D'),
              '',
            );

        final fiscalData = <String, dynamic>{
          'ncm': ncm,
          'origem': _selectedOrigem,
          'cfop': cfop,
          'unidade': _selectedUnidade,
          'cest': cest.isEmpty ? null : cest,
          'icmsSituacaoTributaria': _selectedIcmsSituacaoTributaria,
          'pisSituacaoTributaria': _selectedPisSituacaoTributaria,
          'cofinsSituacaoTributaria': _selectedCofinsSituacaoTributaria,
          'ibsCbsSituacaoTributaria': ibsCbsSituacaoTributaria,
          'ibsCbsClassificacaoTributaria': ibsCbsClassificacaoTributaria,
        };

        if (_isEditing) {
          productData['fiscal'] = fiscalData;
        } else {
          createFiscalData = fiscalData;
        }
      }

      // =======================================================================
      // 6. EDITAR PRODUTO EXISTENTE
      //
      // Produto e reserva de COD sao atualizados na mesma transacao backend.
      // =======================================================================

      if (_isEditing) {
        final requestId = _updateProductRequestId ??= FirebaseFirestore.instance
            .collection('_clientRequestIds').doc().id;
        await ProductUpdateService().update(
          productId: widget.product!.id,
          requestId: requestId,
          data: productData,
          originalStock: _originalProductStock,
        );
      } else {
        // =====================================================================
        // 7. CRIAR PRODUTO NOVO PELO BACKEND
        // =====================================================================

        final createLotes = lotesFiltrados.map<Map<String, dynamic>>((lote) {
          final quantidade = (lote['quantidade'] as num?)?.toInt() ?? 0;

          final validadeRaw = lote['validade'];

          final int validadeMs;

          if (validadeRaw is Timestamp) {
            validadeMs = validadeRaw.toDate().millisecondsSinceEpoch;
          } else if (validadeRaw is DateTime) {
            validadeMs = validadeRaw.millisecondsSinceEpoch;
          } else {
            throw StateError('Lote sem validade valida para criacao.');
          }

          return <String, dynamic>{
            'quantidade': quantidade,
            'validadeMs': validadeMs,
          };
        }).toList();

        final categoryIds = List<String>.from(_selectedCategoryIds);

        // Auto-ID do SDK e gerado apenas localmente.
        // Nenhum documento _clientRequestIds e gravado.
        final requestId = _createProductRequestId ??= FirebaseFirestore.instance
            .collection('_clientRequestIds')
            .doc()
            .id;

        final createProductData = <String, dynamic>{
          'name': name,
          if (cod.isNotEmpty) 'cod': cod,
          'price': price,
          'quantidade': finalQuantidade,
          'lotes': createLotes,
          'minimumStock': minimumStock,
          'imageUrl': imageUrl,
        };

        if (createFiscalData != null) {
          createProductData['fiscal'] = createFiscalData;
        }



        final result = await callSimpleProduct('createProduct',<String, dynamic>{
          'requestId': requestId,
          'product': createProductData,
          'categoryIds': categoryIds,
        });

        final resultRaw = result;

        final resultData = Map<String, dynamic>.from(resultRaw);

        final productId = resultData['productId'];

        if (resultData['success'] != true ||
            productId is! String ||
            productId.trim().isEmpty) {
          throw StateError('Resposta incompleta ao criar produto.');
        }
      }

      if (!mounted) return;

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Produto salvo com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );
    } on ProductUpdateUnconfirmed {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Edição ainda não confirmada. Confira o produto antes de repetir.')),
      );
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;

      final message = error.message?.trim();

      String? reason;

      final details = error.details;

      if (details is Map) {
        reason = details['reason']?.toString();
      }

      if (error.code == 'aborted' && reason == 'taxonomy-conflict') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A categoria deste produto foi alterada em outro acesso. '
              'Reabra o produto para carregar a taxonomia atual e tente novamente.',
            ),
            backgroundColor: Colors.orange,
          ),
        );

        return;
      }

      if (error.code == 'already-exists' && reason == 'duplicate-product-cod') {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Este COD já está sendo usado por outro produto.'),
          backgroundColor: Colors.red,
        ));
        return;
      }
      if (error.code == 'already-exists' && reason == 'request-id-reused') {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
            'A tentativa anterior foi enviada com outros dados. '
            'Repita os dados daquela tentativa para confirmar o resultado '
            'antes de iniciar outra alteração.',
          ),
          backgroundColor: Colors.orange,
        ));
        return;
      }
      final safeMessage = error.code == 'internal' || error.code == 'unknown'
          ? 'Não foi possível salvar o produto. Tente novamente.'
          : (message == null || message.isEmpty
              ? 'Não foi possível salvar o produto. Tente novamente.' : message);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erro ao salvar: '
            '$safeMessage',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Não foi possível salvar o produto. Tente novamente.'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    ImageProvider? provider;

    if (_selectedImageBytes != null) {
      provider = MemoryImage(_selectedImageBytes!);
    } else if (_selectedImageFile != null) {
      provider = FileImage(_selectedImageFile!);
    } else if (_existingImageUrl != null && _existingImageUrl!.isNotEmpty) {
      provider = NetworkImage(_existingImageUrl!);
    }

    return AlertDialog(
      title: Text(_isEditing ? 'Editar Produto' : 'Adicionar Produto'),

      content: SizedBox(
        width: MediaQuery.sizeOf(context).width >= 900 ? 820 : 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ============================================================
                // IMAGEM
                // ============================================================
                Center(
                  child: GestureDetector(
                    onTap: _variants.enabled ? null : _pickImage,
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage: provider,
                      child: provider == null
                          ? const Icon(
                              Icons.add_a_photo,
                              size: 40,
                              color: Colors.grey,
                            )
                          : null,
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // ============================================================
                // NOME
                // ============================================================
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nome do Produto',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Campo obrigatório.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _codController,
                  decoration: const InputDecoration(
                    labelText: 'COD', hintText: 'Ex.: CA-0001-P-PT',
                  ),
                  textCapitalization: TextCapitalization.characters,
                  validator: validateProductCod,
                ),
                const SizedBox(height: 16),

                // ============================================================
                // CATEGORIAS - T4-A1
                //
                // Selecao explicita e independente:
                // marcar uma subcategoria NAO marca automaticamente o pai.
                // Maximo definido pelo contrato backend: 10 IDs.
                // ============================================================
                if (!_variants.existingVariantParent) AbsorbPointer(
                  absorbing: _isLoading || _variantPending != null,
                  child: ProductVariantsForm(
                  draft: _variants,
                  allowPhotoUpload: kIsWeb,
                  readState: widget.variantsReadState,
                  enabled: !_isLoading,
                  parentCod: () => _codController.text,
                  onModeChanged: () {
                    setState(() {});
                    if (_variants.enabled && !_variantOpened) unawaited(_openVariantRegistration());
                  },
                )),
                if (_variants.enabled) ...[
                  if (_variants.existingVariantParent) const SwitchListTile(
                    key: ValueKey('product-variants-toggle'), value: true, onChanged: null,
                    title: Text('Produto com variantes')),
                  _variantOperationalStatus(),
                  if (!_variants.existingProduct) ...[
                    TextFormField(controller: _priceController, key: const ValueKey('variant-base-price'),
                      readOnly: _variantPending != null,
                      decoration: const InputDecoration(labelText: 'Preço base das variantes (R\$)')),
                    TextFormField(controller: _variantCostController, key: const ValueKey('variant-base-cost'),
                      readOnly: _variantPending != null,
                      decoration: const InputDecoration(labelText: 'Custo base (opcional, R\$)')),
                  ],
                ],
                if (!_variants.enabled) ...[
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('stores')
                      .doc(widget.storeId)
                      .collection('categories')
                      .orderBy('name')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final categories = snapshot.data!.docs;

                    final rootCategories = categories.where((category) {
                      final data = category.data() as Map<String, dynamic>;

                      return !data.containsKey('parentCategoryId') ||
                          data['parentCategoryId'] == null;
                    }).toList();

                    final rootCategoryIds = rootCategories
                        .map((category) => category.id)
                        .toSet();

                    final validSubcategoryIds = <String>{};

                    final invalidHierarchyIds = <String>{};

                    final orderedCategories = categories.take(0).toList();

                    for (final root in rootCategories) {
                      orderedCategories.add(root);

                      for (final candidate in categories) {
                        final candidateData =
                            candidate.data() as Map<String, dynamic>;

                        if (candidateData['parentCategoryId'] == root.id) {
                          orderedCategories.add(candidate);

                          validSubcategoryIds.add(candidate.id);
                        }
                      }
                    }

                    for (final category in categories) {
                      if (!rootCategoryIds.contains(category.id) &&
                          !validSubcategoryIds.contains(category.id)) {
                        orderedCategories.add(category);

                        invalidHierarchyIds.add(category.id);
                      }
                    }

                    final availableCategoryIds = categories
                        .map((category) => category.id)
                        .toSet();

                    final unavailableSelectedIds = _selectedCategoryIds
                        .where(
                          (categoryId) =>
                              !availableCategoryIds.contains(categoryId),
                        )
                        .toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Categorias',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text('${_selectedCategoryIds.length}/10'),
                          ],
                        ),

                        const SizedBox(height: 6),

                        const Text(
                          'Selecione até 10 categorias e subcategorias.',
                          style: TextStyle(fontSize: 12),
                        ),

                        if (_categoryEditingLocked) ...[
                          const SizedBox(height: 10),
                          const Text(
                            'A taxonomia atual possui dados inválidos. '
                            'A edição das categorias foi bloqueada para evitar '
                            'correção silenciosa.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],

                        const SizedBox(height: 8),

                        ProductCategoryGroups(
                          options: orderedCategories.map((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            return ProductCategoryOption(
                              doc.id, data['name']?.toString() ?? 'Sem nome',
                              parentId: validSubcategoryIds.contains(doc.id)
                                  ? data['parentCategoryId'] as String : null,
                              invalidHierarchy: invalidHierarchyIds.contains(doc.id),
                            );
                          }).toList(),
                          selectedIds: _selectedCategoryIds,
                          locked: _categoryEditingLocked,
                          onChanged: (id, selected) => setState(() {
                            if (selected) {
                              if (!_selectedCategoryIds.contains(id)) {
                                _selectedCategoryIds.add(id);
                              }
                            } else {
                              _selectedCategoryIds.remove(id);
                            }
                          }),
                        ),

                        if (unavailableSelectedIds.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Associações indisponíveis',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: unavailableSelectedIds.map((categoryId) {
                              return InputChip(
                                avatar: const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  'Categoria indisponível ($categoryId)',
                                ),
                                onDeleted: _categoryEditingLocked
                                    ? null
                                    : () {
                                        setState(() {
                                          _selectedCategoryIds.remove(
                                            categoryId,
                                          );
                                        });
                                      },
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    );
                  },
                ),

                const SizedBox(height: 16),
                // ============================================================
                // PREÇO
                // ============================================================
                TextFormField(
                  controller: _priceController,
                  decoration: const InputDecoration(
                    labelText: 'Preço',
                    prefixText: 'R\$ ',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Informe o preço.';
                    }

                    final parsed = double.tryParse(value.replaceAll(',', '.'));

                    if (parsed == null || parsed < 0) {
                      return 'Preço inválido.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // ============================================================
                // QUANTIDADE
                // ============================================================
                TextFormField(
                  controller: _quantidadeController,
                  decoration: InputDecoration(
                    labelText: _lotes.isNotEmpty
                        ? 'Quantidade (Soma automática dos lotes)'
                        : 'Quantidade Manual',
                    filled: _lotes.isNotEmpty,
                    fillColor: _lotes.isNotEmpty
                        ? Colors.grey.withOpacity(0.1)
                        : null,
                  ),
                  readOnly: _lotes.isNotEmpty,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Campo obrigatório.';
                    }

                    if (int.tryParse(value) == null || int.parse(value) < 0) {
                      return 'Número inválido.';
                    }

                    return null;
                  },
                ),

                // ============================================================
                // LOTES
                // ============================================================
                const Divider(height: 32),

                const Text(
                  'Gerenciar Lotes',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _selecionarData(context),
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        _dataValidadeSelecionada == null
                            ? 'Data'
                            : DateFormat(
                                'dd/MM/yyyy',
                              ).format(_dataValidadeSelecionada!),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: TextFormField(
                        controller: _loteQuantidadeController,
                        decoration: const InputDecoration(
                          labelText: 'Quantidade',
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                    ),

                    IconButton(
                      icon: const Icon(
                        Icons.add_circle,
                        color: Colors.blue,
                        size: 32,
                      ),
                      onPressed: () {
                        final qtd = int.tryParse(
                          _loteQuantidadeController.text,
                        );

                        if (qtd != null &&
                            qtd > 0 &&
                            _dataValidadeSelecionada != null) {
                          setState(() {
                            _lotes.add({
                              'quantidade': qtd,
                              'validade': Timestamp.fromDate(
                                _dataValidadeSelecionada!,
                              ),
                            });

                            _sincronizarTotalManual();
                          });

                          _loteQuantidadeController.clear();

                          _dataValidadeSelecionada = null;
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Informe a Qtd e a Validade!'),
                              backgroundColor: Colors.orange,
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Column(
                  children: _lotes.asMap().entries.map((entry) {
                    final index = entry.key;

                    final lote = entry.value;

                    final validadeRaw = lote['validade'];

                    DateTime? validade;

                    if (validadeRaw is Timestamp) {
                      validade = validadeRaw.toDate();
                    } else if (validadeRaw is DateTime) {
                      validade = validadeRaw;
                    }

                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        validade != null
                            ? 'Qtd: ${lote['quantidade']} | Vence: ${DateFormat('dd/MM/yyyy').format(validade)}'
                            : 'Qtd: ${lote['quantidade']}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          setState(() {
                            _lotes.removeAt(index);

                            _sincronizarTotalManual();
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),

                // ============================================================
                // ESTOQUE MÍNIMO
                // ============================================================
                TextFormField(
                  controller: _minimumStockController,
                  decoration: const InputDecoration(
                    labelText: 'Estoque Mínimo para Alerta',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),

                // ============================================================
                // DADOS FISCAIS
                //
                // EXCLUSIVO BUSINESS
                // ============================================================
                if (widget.isBusiness) ...[
                  const SizedBox(height: 24),

                  const Divider(),

                  const SizedBox(height: 8),

                  // ==========================================================
                  // CABEÇALHO
                  // ==========================================================
                  Row(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        color: Colors.deepPurple,
                      ),

                      const SizedBox(width: 8),

                      const Expanded(
                        child: Text(
                          'Dados Fiscais',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'BUSINESS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurple,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  Text(
                    'Informações utilizadas na emissão fiscal do produto.',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),

                  const SizedBox(height: 20),

                  // ==========================================================
                  // NCM
                  // ==========================================================
                  TextFormField(
                    controller: _ncmController,
                    decoration: InputDecoration(
                      labelText: 'NCM',
                      hintText: 'Ex.: 61091000',
                      helperText: 'Classificação fiscal do produto - 8 dígitos',
                      prefixIcon: const Icon(Icons.tag_outlined),

                      suffixIcon: IconButton(
                        tooltip: 'Pesquisar NCM',
                        onPressed: _openNcmSearch,
                        icon: const Icon(Icons.search),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    validator: (value) {
                      if (!widget.isBusiness) {
                        return null;
                      }

                      final clean = (value ?? '').replaceAll(RegExp(r'\D'), '');

                      // O produto pode ser salvo com o fiscal ainda pendente.
                      // A emissão NFC-e fará a validação obrigatória depois.
                      if (clean.isEmpty) {
                        return null;
                      }

                      if (clean.length != 8) {
                        return 'O NCM deve possuir 8 dígitos.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // ==========================================================
                  // ORIGEM
                  // ==========================================================
                  DropdownButtonFormField<String>(
                    value: _selectedOrigem,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Origem da Mercadoria',
                      prefixIcon: Icon(Icons.public_outlined),
                    ),
                    items: _origens.entries
                        .map(
                          (entry) => DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(
                              entry.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setState(() {
                        _selectedOrigem = value;
                      });
                    },
                  ),

                  const SizedBox(height: 16),

                  // ==========================================================
                  // CFOP
                  // ==========================================================
                  TextFormField(
                    controller: _cfopController,
                    decoration: const InputDecoration(
                      labelText: 'CFOP',
                      hintText: 'Ex.: 5102',
                      helperText: 'Código fiscal utilizado na operação',
                      prefixIcon: Icon(Icons.numbers_outlined),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    validator: (value) {
                      if (!widget.isBusiness) {
                        return null;
                      }

                      final clean = (value ?? '').replaceAll(RegExp(r'\D'), '');

                      if (clean.isEmpty) {
                        return null;
                      }

                      if (clean.length != 4) {
                        return 'O CFOP deve possuir 4 dígitos.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // ==========================================================
                  // UNIDADE COMERCIAL
                  // ==========================================================
                  DropdownButtonFormField<String>(
                    value: _selectedUnidade,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Unidade Comercial',
                      prefixIcon: Icon(Icons.straighten_outlined),
                    ),
                    items: _unidades.entries
                        .map(
                          (entry) => DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(
                              entry.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setState(() {
                        _selectedUnidade = value;
                      });
                    },
                  ),

                  const SizedBox(height: 16),

                  // ==========================================================
                  // CEST
                  //
                  // Opcional, pois nem todo produto exige.
                  // ==========================================================
                  TextFormField(
                    controller: _cestController,
                    decoration: const InputDecoration(
                      labelText: 'CEST',
                      hintText: 'Opcional',
                      helperText: 'Preencha quando aplicável ao produto',
                      prefixIcon: Icon(Icons.description_outlined),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(7),
                    ],
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return null;
                      }

                      final clean = value.replaceAll(RegExp(r'\D'), '');

                      if (clean.length != 7) {
                        return 'O CEST deve possuir 7 dígitos.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 20),

                  DropdownButtonFormField<String>(
                    value: _selectedIcmsSituacaoTributaria,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'CSOSN / ICMS',
                      helperText: 'Situação tributária do ICMS',
                      prefixIcon: Icon(Icons.account_balance_outlined),
                    ),
                    items: _icmsSituacoes.entries
                        .map(
                          (entry) => DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(
                              entry.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null)
                        setState(() => _selectedIcmsSituacaoTributaria = value);
                    },
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    value: _selectedPisSituacaoTributaria,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'CST PIS',
                      helperText: 'Situação tributária do PIS',
                      prefixIcon: Icon(Icons.receipt_outlined),
                    ),
                    items: _pisCofinsSituacoes.entries
                        .map(
                          (entry) => DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(
                              entry.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null)
                        setState(() => _selectedPisSituacaoTributaria = value);
                    },
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    value: _selectedCofinsSituacaoTributaria,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'CST COFINS',
                      helperText: 'Situação tributária da COFINS',
                      prefixIcon: Icon(Icons.receipt_long_outlined),
                    ),
                    items: _pisCofinsSituacoes.entries
                        .map(
                          (entry) => DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(
                              entry.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null)
                        setState(
                          () => _selectedCofinsSituacaoTributaria = value,
                        );
                    },
                  ),

                  const SizedBox(height: 20),

                  // ==========================================================
                  // IBS / CBS - REFORMA TRIBUTÁRIA 2026
                  //
                  // Não oferecemos valores padrão. Os dois códigos precisam
                  // corresponder ao enquadramento fiscal real do produto.
                  // ==========================================================
                  TextFormField(
                    controller: _ibsCbsSituacaoTributariaController,
                    decoration: const InputDecoration(
                      labelText: 'CST IBS/CBS',
                      hintText: '3 dígitos',
                      helperText:
                          'Obrigatório para emitir NFC-e; pode ficar pendente no cadastro',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    validator: (value) {
                      if (!widget.isBusiness) {
                        return null;
                      }

                      final clean = (value ?? '').replaceAll(RegExp(r'\D'), '');

                      if (clean.isEmpty) {
                        return null;
                      }

                      if (clean.length != 3) {
                        return 'O CST IBS/CBS deve possuir 3 dígitos.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _ibsCbsClassificacaoTributariaController,
                    decoration: const InputDecoration(
                      labelText: 'Classificação Tributária IBS/CBS',
                      hintText: 'cClassTrib - 6 dígitos',
                      helperText:
                          'Obrigatório para emitir NFC-e; pode ficar pendente no cadastro',
                      prefixIcon: Icon(Icons.rule_folder_outlined),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    validator: (value) {
                      if (!widget.isBusiness) {
                        return null;
                      }

                      final clean = (value ?? '').replaceAll(RegExp(r'\D'), '');

                      if (clean.isEmpty) {
                        return null;
                      }

                      if (clean.length != 6) {
                        return 'A classificação tributária deve possuir 6 dígitos.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 12),

                  // ==========================================================
                  // AVISO
                  // ==========================================================
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.withOpacity(0.35)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 20, color: Colors.amber),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Você pode salvar o produto com dados fiscais pendentes. Para emitir NFC-e, NCM, CFOP, CST IBS/CBS, cClassTrib e os demais campos fiscais deverão estar válidos.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                ],
              ],
            ),
          ),
        ),
      ),

      // ======================================================================
      // AÇÕES
      // ======================================================================
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),

        ElevatedButton(
          onPressed: _isLoading || _variants.existingVariantParent ||
            (_variants.enabled && (!_variantOpened || _variantOpening)) ? null : _saveProduct,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Salvar'),
        ),
      ],
    );
  }
}

// ============================================================================
// WIDGET DO DIÁLOGO
// ============================================================================

class ProductRegistrationDialog extends StatefulWidget {
  final String storeId;
  final DocumentSnapshot? product;
  // Local preview port. Operational reads use the authenticated registration access.
  final ProductVariantsReadState? variantsReadState;
  final Future<VariantProductRegistration> Function(String)? variantRegistrationFactory;

  // Informa se a loja possui Business ativo.
  final bool isBusiness;

  const ProductRegistrationDialog({
    super.key,
    required this.storeId,
    required this.isBusiness,
    this.product,
    this.variantsReadState,
    this.variantRegistrationFactory,
  });

  @override
  State<ProductRegistrationDialog> createState() => _ProductDialogState();
}

// ============================================================================
// TELA GERENCIAR PRODUTOS
// ============================================================================

class ManageProductsScreen extends StatefulWidget {
  final String storeId;
  // Explicit local/demo injection only. All existing remote call sites omit it.
  final ProductCadastralEditAccess? localCadastralEdit;

  final String? editCatalogId;
  final String? editCatalogTitle;
  final String? editCatalogExpiresAt;
  final List<String> initialCatalogProductIds;
  final Map<String, dynamic> initialCatalogDynamicSections;

  const ManageProductsScreen({
    super.key,
    required this.storeId,
    this.localCadastralEdit,
    this.editCatalogId,
    this.editCatalogTitle,
    this.editCatalogExpiresAt,
    this.initialCatalogProductIds = const <String>[],
    this.initialCatalogDynamicSections = const <String, dynamic>{},
  });

  @override
  State<ManageProductsScreen> createState() => _ManageProductsScreenState();
}

class _ManageProductsScreenState extends State<ManageProductsScreen> {
  static String get _catalogPublicBaseUrl =>
      AppConfiguration.environment.publicBaseUrl;

  final _searchController = TextEditingController();

  // ==========================================================================
  // PLANO DA LOJA
  //
  // Escutamos o documento da loja em tempo real.
  // Se a assinatura mudar de PRO para Business com esta tela aberta,
  // a permissão é atualizada automaticamente.
  // ==========================================================================

  StreamSubscription<DocumentSnapshot>? _storeSubscription;

  bool _isBusiness = false;
  bool _planLoaded = false;
  // ==========================================================================
  // CATÁLOGO — MODO DE SELEÇÃO
  // ==========================================================================

  bool _isCatalogSelectionMode = false;

  bool get _isEditingCatalog =>
      widget.editCatalogId?.trim().isNotEmpty == true;

  final Set<String> _selectedCatalogProductIds = <String>{};

  static const List<String> _catalogDynamicSectionIds = <String>[
    'suggestions',
    'offers',
    'completeOrder',
  ];

  static const Map<String, String> _catalogDynamicSectionTitles =
      <String, String>{
    'suggestions': 'Sugestões para você',
    'offers': 'Ofertas',
    'completeOrder': 'Complete seu pedido',
  };

  static const Map<String, String> _catalogDynamicSectionDescriptions =
      <String, String>{
    'suggestions':
        'Mostre outros produtos que podem interessar ao cliente.',
    'offers':
        'Destaque produtos das categorias escolhidas nesta área.',
    'completeOrder':
        'Mostre produtos que podem complementar a compra do cliente.',
  };

  late Map<String, dynamic> _catalogDynamicSections;
  final Map<String, String> _dynamicCategoryLabels = {};

  Map<String, dynamic> _defaultCatalogDynamicSections() {
    return <String, dynamic>{
      for (final sectionId in _catalogDynamicSectionIds)
        sectionId: <String, dynamic>{
          'enabled': false,
          'categoryIds': <String>[],
        },
    };
  }

  Map<String, dynamic> _normalizeCatalogDynamicSections(
    Map<String, dynamic> rawSections,
  ) {
    final normalized = _defaultCatalogDynamicSections();

    for (final sectionId in _catalogDynamicSectionIds) {
      final rawSection = rawSections[sectionId];

      if (rawSection is! Map) {
        continue;
      }

      final rawEnabled = rawSection['enabled'];
      final rawCategoryIds = rawSection['categoryIds'];

      if (rawEnabled is! bool ||
          rawCategoryIds is! List ||
          rawCategoryIds.length > 10) {
        continue;
      }

      final categoryIds = <String>[];
      final seenCategoryIds = <String>{};
      var valid = true;

      for (final rawId in rawCategoryIds) {
        if (rawId is! String ||
            rawId.isEmpty ||
            rawId.trim() != rawId ||
            rawId.contains('/') ||
            !seenCategoryIds.add(rawId)) {
          valid = false;
          break;
        }

        categoryIds.add(rawId);
      }

      if (!valid || (rawEnabled && categoryIds.isEmpty)) {
        continue;
      }

      normalized[sectionId] = <String, dynamic>{
        'enabled': rawEnabled,
        'categoryIds': categoryIds,
      };
    }

    return normalized;
  }

  Map<String, dynamic> _catalogDynamicSectionsPayload() {
    final payload = <String, dynamic>{};

    for (final sectionId in _catalogDynamicSectionIds) {
      final section = _catalogDynamicSections[sectionId];

      if (section is! Map) {
        payload[sectionId] = <String, dynamic>{
          'enabled': false,
          'categoryIds': <String>[],
        };
        continue;
      }

      final rawCategoryIds = section['categoryIds'];

      payload[sectionId] = <String, dynamic>{
        'enabled': section['enabled'] == true,
        'categoryIds': rawCategoryIds is List
            ? rawCategoryIds
                .whereType<String>()
                .toList(growable: false)
            : <String>[],
      };
    }

    return payload;
  }

  int get _selectedCatalogProductCount => _selectedCatalogProductIds.length;

  bool _isCatalogProductSelected(String productId) {
    return _selectedCatalogProductIds.contains(productId);
  }

  bool _isCatalogProductAvailable(Map<String, dynamic> productData) {
    final quantidade = productData['quantidade'];

    return productData['productKind'] == 'variantParent' || quantidade is num && quantidade > 0;
  }

  String _buildCatalogPublicUrl({
    required String publicSlug,
    required String publicToken,
  }) {
    return '$_catalogPublicBaseUrl/$publicSlug/catalogo/$publicToken';
  }

  void _enterCatalogSelectionMode() {
    if (_isCatalogSelectionMode) {
      return;
    }

    setState(() {
      _isCatalogSelectionMode = true;
      _selectedCatalogProductIds.clear();
    });
  }

  void _toggleCatalogProduct(String productId) {
    if (!_isCatalogSelectionMode) {
      return;
    }

    final normalizedProductId = productId.trim();

    if (normalizedProductId.isEmpty) {
      return;
    }

    setState(() {
      if (_selectedCatalogProductIds.contains(normalizedProductId)) {
        _selectedCatalogProductIds.remove(normalizedProductId);
      } else {
        _selectedCatalogProductIds.add(normalizedProductId);
      }
    });
  }

  List<String> _effectiveCatalogCategoryIds(Map<String, dynamic> productData) {
    if (productData.containsKey('categoryIds')) {
      final rawCategoryIds = productData['categoryIds'];

      if (rawCategoryIds is! List || rawCategoryIds.length > 10) {
        return const <String>[];
      }

      final categoryIds = <String>[];
      final seenCategoryIds = <String>{};

      for (final rawId in rawCategoryIds) {
        if (rawId is! String ||
            rawId.isEmpty ||
            rawId.trim() != rawId ||
            rawId.contains('/') ||
            !seenCategoryIds.add(rawId)) {
          return const <String>[];
        }

        categoryIds.add(rawId);
      }

      return categoryIds;
    }

    final legacyCategoryId = productData['categoryId'];

    if (legacyCategoryId is String &&
        legacyCategoryId.isNotEmpty &&
        legacyCategoryId.trim() == legacyCategoryId &&
        !legacyCategoryId.contains('/')) {
      return <String>[legacyCategoryId];
    }

    return const <String>[];
  }

  Set<String> _catalogCategoryProductIds(
    String categoryId,
    List<QueryDocumentSnapshot> products,
  ) {
    final normalizedCategoryId = categoryId.trim();

    if (normalizedCategoryId.isEmpty) {
      return <String>{};
    }

    return products
        .where((doc) {
          final data = doc.data() as Map<String, dynamic>;

          return _isCatalogProductAvailable(data) &&
              _effectiveCatalogCategoryIds(data).contains(normalizedCategoryId);
        })
        .map((doc) => doc.id)
        .toSet();
  }

  bool _isCatalogCategoryFullySelected(
    String categoryId,
    List<QueryDocumentSnapshot> products,
  ) {
    final categoryProductIds = _catalogCategoryProductIds(categoryId, products);

    if (categoryProductIds.isEmpty) {
      return false;
    }

    return categoryProductIds.every(_selectedCatalogProductIds.contains);
  }

  int _selectedCatalogCategoryProductCount(
    String categoryId,
    List<QueryDocumentSnapshot> products,
  ) {
    final categoryProductIds = _catalogCategoryProductIds(categoryId, products);

    return categoryProductIds.where(_selectedCatalogProductIds.contains).length;
  }

  void _toggleCatalogCategory(
    String categoryId,
    List<QueryDocumentSnapshot> products,
  ) {
    if (!_isCatalogSelectionMode) {
      return;
    }

    final categoryProductIds = _catalogCategoryProductIds(categoryId, products);

    if (categoryProductIds.isEmpty) {
      return;
    }

    final allSelected = categoryProductIds.every(
      _selectedCatalogProductIds.contains,
    );

    setState(() {
      if (allSelected) {
        _selectedCatalogProductIds.removeAll(categoryProductIds);
      } else {
        _selectedCatalogProductIds.addAll(categoryProductIds);
      }
    });
  }

  Future<void> _showCatalogCategorySelector(
    List<QueryDocumentSnapshot> products,
  ) async {
    final effectiveCategoryIds = <String>{};

    for (final productDoc in products) {
      final data = productDoc.data() as Map<String, dynamic>;

      if (!_isCatalogProductAvailable(data)) {
        continue;
      }

      effectiveCategoryIds.addAll(_effectiveCatalogCategoryIds(data));
    }

    if (effectiveCategoryIds.isEmpty) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhuma categoria disponível para seleção.'),
        ),
      );

      return;
    }

    final categorySnapshot = await FirebaseFirestore.instance
        .collection('stores')
        .doc(widget.storeId)
        .collection('categories')
        .orderBy('name')
        .get();

    if (!mounted) {
      return;
    }

    final categories = <String, String>{};

    for (final categoryDoc in categorySnapshot.docs) {
      if (!effectiveCategoryIds.contains(categoryDoc.id)) {
        continue;
      }

      final categoryData = categoryDoc.data();
      final categoryName = categoryData['name']?.toString().trim() ?? '';

      if (categoryName.isEmpty) {
        continue;
      }

      categories[categoryDoc.id] = categoryName;
    }

    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhuma categoria disponível para seleção.'),
        ),
      );

      return;
    }

    final sortedCategories = categories.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Selecionar por categoria'),
              content: SizedBox(
                width: 480,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: sortedCategories.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final category = sortedCategories[index];

                    final totalCount = _catalogCategoryProductIds(
                      category.key,
                      products,
                    ).length;

                    final selectedCount = _selectedCatalogCategoryProductCount(
                      category.key,
                      products,
                    );

                    final fullySelected = _isCatalogCategoryFullySelected(
                      category.key,
                      products,
                    );

                    final bool? checkboxValue = fullySelected
                        ? true
                        : selectedCount > 0
                        ? null
                        : false;

                    return CheckboxListTile(
                      value: checkboxValue,
                      tristate: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(category.value),
                      subtitle: Text(
                        totalCount == 0
                            ? 'Nenhum produto disponível'
                            : '$selectedCount de $totalCount disponíveis selecionados',
                      ),
                      onChanged: totalCount == 0
                          ? null
                          : (_) {
                              _toggleCatalogCategory(category.key, products);

                              setDialogState(() {});
                            },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Concluir'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<List<String>?> _showDynamicCatalogCategorySelector({
    required String sectionTitle,
    required List<String> initialSelectedCategoryIds,
  }) async {
    try {
      final categorySnapshot = await FirebaseFirestore.instance
          .collection('stores')
          .doc(widget.storeId)
          .collection('categories')
          .orderBy('name')
          .get();

      if (!mounted) {
        return null;
      }

      final categories = categorySnapshot.docs;

      final rootCategories = categories.where((category) {
        final data = category.data();

        return !data.containsKey('parentCategoryId') ||
            data['parentCategoryId'] == null;
      }).toList();

      final options = <Map<String, String?>>[];

      for (final root in rootCategories) {
        final rootData = root.data();
        final rootName =
            rootData['name']?.toString().trim() ?? '';

        if (rootName.isEmpty) {
          continue;
        }

        options.add(<String, String?>{
          'id': root.id,
          'name': rootName,
          'parentName': null,
        });


        for (final candidate in categories) {
          final candidateData = candidate.data();

          if (candidateData['parentCategoryId'] != root.id) {
            continue;
          }

          final candidateName =
              candidateData['name']?.toString().trim() ?? '';

          if (candidateName.isEmpty) {
            continue;
          }

          options.add(<String, String?>{
            'id': candidate.id,
            'name': candidateName,
            'parentName': rootName,
          });

        }
      }

      for (final option in options) {
        _dynamicCategoryLabels[option['id']!] = option['parentName'] == null
            ? option['name']!
            : '${option['parentName']} └ ${option['name']}';
      }
      if (options.isEmpty) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Nenhuma categoria válida está cadastrada na loja.',
              ),
            ),
          );

        return null;
      }

      final selectedCategoryIds = initialSelectedCategoryIds
          .toSet();

      return showDialog<List<String>>(
        context: context,
        builder: (selectorDialogContext) {
          return StatefulBuilder(
            builder: (context, setSelectorState) {
              return AlertDialog(
                title: Text(
                  'Categorias — $sectionTitle',
                ),
                content: SizedBox(
                  width: 520,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxHeight: 520,
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: options.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final option = options[index];

                        final categoryId =
                            option['id'] ?? '';

                        final categoryName =
                            option['name'] ?? 'Sem nome';

                        final parentName =
                            option['parentName'];

                        final isSelected =
                            selectedCategoryIds.contains(
                          categoryId,
                        );

                        final isSubcategory =
                            parentName != null;

                        return Padding(
                          padding: EdgeInsets.only(
                            left: isSubcategory ? 24 : 0,
                          ),
                          child: CheckboxListTile(
                            value: isSelected,
                            dense: true,
                            visualDensity:
                                VisualDensity.compact,
                            controlAffinity:
                                ListTileControlAffinity.leading,
                            title: Text(categoryName),
                            subtitle: isSubcategory
                                ? Text(
                                    'Subcategoria de $parentName',
                                  )
                                : null,
                            onChanged: (selected) {
                              if (selected == null) {
                                return;
                              }

                              if (selected &&
                                  !isSelected &&
                                  selectedCategoryIds.length >= 10) {
                                ScaffoldMessenger.of(
                                  this.context,
                                )
                                  ..clearSnackBars()
                                  ..showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Cada seção pode usar no máximo '
                                        '10 categorias.',
                                      ),
                                    ),
                                  );

                                return;
                              }

                              setSelectorState(() {
                                if (selected) {
                                  selectedCategoryIds.add(
                                    categoryId,
                                  );
                                } else {
                                  selectedCategoryIds.remove(
                                    categoryId,
                                  );
                                }
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () =>
                        Navigator.of(
                          selectorDialogContext,
                        ).pop(),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () {
                      final orderedSelectedIds = selectedCategoryIds
                          .toList(growable: false);

                      Navigator.of(
                        selectorDialogContext,
                      ).pop(orderedSelectedIds);
                    },
                    child: const Text('Concluir'),
                  ),
                ],
              );
            },
          );
        },
      );
    } catch (_) {
      if (!mounted) {
        return null;
      }

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar as categorias da loja.',
            ),
            backgroundColor: Colors.red,
          ),
        );

      return null;
    }
  }

  Future<Map<String, dynamic>?> _showCreateCatalogDialog() async {
    final selectedProductIds = _selectedCatalogProductIds.toList(
      growable: false,
    );

    if (selectedProductIds.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _isEditingCatalog
                  ? 'Selecione pelo menos um produto para manter no catálogo.'
                  : 'Selecione pelo menos um produto para criar o catálogo.',
            ),
          ),
        );

      return null;
    }

    if (selectedProductIds.length > 200) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('O catálogo pode ter no máximo 200 produtos.'),
            backgroundColor: Colors.red,
          ),
        );

      return null;
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('stores').doc(widget.storeId)
          .collection('categories').orderBy('name').get();
      final names = {for (final doc in snapshot.docs)
        doc.id: doc.data()['name']?.toString() ?? doc.id};
      for (final doc in snapshot.docs) {
        final parent = doc.data()['parentCategoryId'];
        _dynamicCategoryLabels[doc.id] = parent is String
            ? '${names[parent] ?? parent} └ ${names[doc.id]}'
            : names[doc.id]!;
      }
    } catch (_) {
      // Preserve persisted IDs when category labels are unavailable.
    }
    if (!mounted) return null;

    final draftDynamicSections =
        _normalizeCatalogDynamicSections(
      _catalogDynamicSectionsPayload(),
    );

    final titleController = TextEditingController(
      text: _isEditingCatalog
          ? (widget.editCatalogTitle ?? '')
          : '',
    );

    int expiresInDays = 7;
    bool previewLoading = false;
    String? titleError;
    String? dynamicSectionsError;

    final config = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            bool validateDraft() {
              final title =
                  titleController.text.trim();

              if (title.isEmpty) {
                setDialogState(() {
                  titleError =
                      'Informe um título para o catálogo.';
                });
                return false;
              }

              String? invalidSectionTitle;

              for (final sectionId
                  in _catalogDynamicSectionIds) {
                final rawSection =
                    draftDynamicSections[sectionId];

                if (rawSection is! Map ||
                    rawSection['enabled'] != true) {
                  continue;
                }

                final rawCategoryIds =
                    rawSection['categoryIds'];

                final categoryIds =
                    rawCategoryIds is List
                        ? rawCategoryIds
                            .whereType<String>()
                            .toList(
                              growable: false,
                            )
                        : <String>[];

                if (categoryIds.isEmpty) {
                  invalidSectionTitle =
                      _catalogDynamicSectionTitles[
                            sectionId
                          ] ??
                          sectionId;
                  break;
                }
              }

              if (invalidSectionTitle != null) {
                setDialogState(() {
                  dynamicSectionsError =
                      'Selecione pelo menos uma categoria para esta seção.';
                });

                return false;
              }

              return true;
            }

            return CatalogConfigurationDialog(
              title: Text(
                _isEditingCatalog
                    ? 'Editar catálogo'
                    : 'Configurar catálogo',
              ),
              content: SizedBox(
                width: 460,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: titleController,
                      autofocus: true,
                      maxLength: 100,
                      decoration: InputDecoration(
                        labelText: 'Título do catálogo',
                        hintText: 'Ex.: Catálogo Setembro',
                        errorText: titleError,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) {
                        if (titleError == null) {
                          return;
                        }

                        setDialogState(() {
                          titleError = null;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    if (!_isEditingCatalog)
                      DropdownButtonFormField<int>(
                        value: expiresInDays,
                        decoration: const InputDecoration(
                          labelText: 'Validade do catálogo',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('1 dia')),
                          DropdownMenuItem(value: 3, child: Text('3 dias')),
                          DropdownMenuItem(value: 7, child: Text('7 dias')),
                          DropdownMenuItem(value: 15, child: Text('15 dias')),
                          DropdownMenuItem(value: 30, child: Text('30 dias')),
                        ],
                        onChanged: (value) {
                          if (value == null) {
                            return;
                          }

                          setDialogState(() {
                            expiresInDays = value;
                          });
                        },
                      ),
                    if (_isEditingCatalog)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.event_outlined,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'A validade atual será mantida. '
                                'Editar o catálogo não renova o vencimento.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 12),
                    const Text(
                      'Seções inteligentes',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text('Opcional'),
                    const SizedBox(height: 6),
                    Text(
                      'Escolha categorias para preencher automaticamente '
                      'as áreas extras do catálogo. Produtos novos dessas '
                      'categorias poderão aparecer sem seleção manual.',
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final sectionId
                        in _catalogDynamicSectionIds) ...[
                      Builder(
                        builder: (context) {
                          final rawSection =
                              draftDynamicSections[sectionId];

                          final section = rawSection is Map
                              ? rawSection
                              : const <String, dynamic>{};

                          final enabled =
                              section['enabled'] == true;

                          final rawCategoryIds =
                              section['categoryIds'];

                          final categoryIds =
                              rawCategoryIds is List
                                  ? rawCategoryIds
                                      .whereType<String>()
                                      .toList(
                                        growable: false,
                                      )
                                  : <String>[];

                          final sectionTitle =
                              _catalogDynamicSectionTitles[
                                    sectionId
                                  ] ??
                                  sectionId;

                          final description =
                              _catalogDynamicSectionDescriptions[
                                    sectionId
                                  ] ??
                                  '';

                          return CatalogDynamicSectionCard(
                            title: sectionTitle,
                            description: description,
                            enabled: enabled,
                            categoryLabels: [
                              for (final id in categoryIds)
                                _dynamicCategoryLabels[id] ?? id,
                            ],
                            showError: dynamicSectionsError != null &&
                                enabled && categoryIds.isEmpty,
                            onEnabledChanged: (value) {
                              setDialogState(() {
                                draftDynamicSections[sectionId] = {
                                  'enabled': value,
                                  'categoryIds': categoryIds,
                                };
                              });
                            },
                            onSelectCategories: () async {
                              final updatedCategoryIds =
                                  await _showDynamicCatalogCategorySelector(
                                sectionTitle: sectionTitle,
                                initialSelectedCategoryIds: categoryIds,
                              );
                              if (updatedCategoryIds == null ||
                                  !dialogContext.mounted) {
                                return;
                              }
                              setDialogState(() {
                                draftDynamicSections[sectionId] = {
                                  'enabled': enabled,
                                  'categoryIds': updatedCategoryIds,
                                };
                              });
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      '${selectedProductIds.length} '
                      '${selectedProductIds.length == 1 ? 'produto selecionado' : 'produtos selecionados'}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                CatalogPreviewButton(
                  isEditing: _isEditingCatalog,
                  onLoadingChanged: (value) => setDialogState(() {
                    previewLoading = value;
                  }),
                  draft: () {
                    if (!validateDraft()) return null;
                    return {
                      'title': titleController.text.trim(),
                      'productIds': selectedProductIds,
                      'expiresInDays': expiresInDays,
                      'dynamicSections': _normalizeCatalogDynamicSections(
                        draftDynamicSections,
                      ),
                    };
                  },
                ),
                TextButton(
                  onPressed: previewLoading ? null : () =>
                      Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: previewLoading ? null : () {
                    if (!validateDraft()) return;
                    final title = titleController.text.trim();

                    Navigator.of(dialogContext).pop({
                      'title': title,
                      if (!_isEditingCatalog)
                        'expiresInDays': expiresInDays,
                      'dynamicSections':
                          _normalizeCatalogDynamicSections(
                        draftDynamicSections,
                      ),
                    });
                  },
                  icon: Icon(
                    _isEditingCatalog
                        ? Icons.save_outlined
                        : Icons.menu_book_outlined,
                  ),
                  label: Text(
                    _isEditingCatalog
                        ? 'Salvar alterações'
                        : 'Criar catálogo',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (config == null || !mounted) {
      titleController.dispose();
      return null;
    }

    final title =
        config['title']?.toString().trim() ?? '';

    final rawDynamicSectionsConfig =
        config['dynamicSections'];

    if (rawDynamicSectionsConfig is! Map) {
      titleController.dispose();
      return null;
    }

    final dynamicSections =
        _normalizeCatalogDynamicSections(
      Map<String, dynamic>.from(
        rawDynamicSectionsConfig,
      ),
    );

    _catalogDynamicSections = dynamicSections;

    titleController.dispose();

    if (title.isEmpty) {
      return null;
    }

    if (_isEditingCatalog) {
      final result = await _updateCatalog(
        title: title,
        productIds: selectedProductIds,
        dynamicSections: dynamicSections,
      );

      if (result == null || !mounted) {
        return null;
      }

      Navigator.of(context).pop(true);
      return null;
    }

    final expiresInDaysValue =
        config['expiresInDays'];

    if (expiresInDaysValue is! int) {
      return null;
    }

    return _createCatalog(
      title: title,
      productIds: selectedProductIds,
      expiresInDays: expiresInDaysValue,
      dynamicSections: dynamicSections,
    );
  }
  Future<Map<String, dynamic>?> _updateCatalog({
    required String title,
    required List<String> productIds,
    required Map<String, dynamic> dynamicSections,
  }) async {
    final catalogId = widget.editCatalogId?.trim() ?? '';

    if (catalogId.isEmpty) {
      return null;
    }

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'updateCatalog',
        options: HttpsCallableOptions(
          timeout: const Duration(seconds: 30),
        ),
      );

      final response = await callable.call({
        'catalogId': catalogId,
        'title': title,
        'productIds': productIds,
        'dynamicSections': dynamicSections,
      });

      final rawData = response.data;

      if (rawData is! Map || rawData['success'] != true) {
        throw const FormatException(
          'Resposta inválida ao atualizar catálogo.',
        );
      }

      return Map<String, dynamic>.from(rawData);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) {
        return null;
      }

      final message =
          error.message?.trim().isNotEmpty == true
              ? error.message!
              : 'Não foi possível atualizar o catálogo.';

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
          ),
        );

      return null;
    } catch (_) {
      if (!mounted) {
        return null;
      }

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível atualizar o catálogo.',
            ),
            backgroundColor: Colors.red,
          ),
        );

      return null;
    }
  }
  Future<Map<String, dynamic>?> _createCatalog({
    required String title,
    required List<String> productIds,
    required int expiresInDays,
    required Map<String, dynamic> dynamicSections,
  }) async {
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'createCatalog',
      );

      final response = await callable.call({
        'title': title,
        'productIds': productIds,
        'expiresInDays': expiresInDays,
        'dynamicSections': dynamicSections,
      });

      final rawData = response.data;

      if (rawData is! Map) {
        throw const FormatException('Resposta inválida ao criar catálogo.');
      }

      final data = Map<String, dynamic>.from(rawData);

      final catalogId = data['catalogId']?.toString().trim() ?? '';
      final publicSlug = data['publicSlug']?.toString().trim() ?? '';

      final publicToken = data['publicToken']?.toString().trim() ?? '';

      if (data['success'] != true ||
          catalogId.isEmpty ||
          publicSlug.isEmpty ||
          publicToken.isEmpty) {
        throw const FormatException('Resposta incompleta ao criar catálogo.');
      }

      final publicUrl = _buildCatalogPublicUrl(
        publicSlug: publicSlug,
        publicToken: publicToken,
      );

      data['publicUrl'] = publicUrl;

      return data;
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) {
        return null;
      }

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message ?? 'Não foi possível criar o catálogo.'),
            backgroundColor: Colors.red,
          ),
        );

      return null;
    } catch (e) {
      debugPrint('Erro inesperado ao criar catálogo: $e');

      if (!mounted) {
        return null;
      }

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Não foi possível criar o catálogo.'),
            backgroundColor: Colors.red,
          ),
        );

      return null;
    }
  }

  void _cancelCatalogSelection() {
    if (!_isCatalogSelectionMode && _selectedCatalogProductIds.isEmpty) {
      return;
    }

    setState(() {
      _isCatalogSelectionMode = false;
      _selectedCatalogProductIds.clear();
    });
  }

  // ==========================================================================
  // INIT
  // ==========================================================================

  @override
  void initState() {
    super.initState();

    _catalogDynamicSections = _normalizeCatalogDynamicSections(
      Map<String, dynamic>.from(
        widget.initialCatalogDynamicSections,
      ),
    );

    if (_isEditingCatalog) {
      _isCatalogSelectionMode = true;
      _selectedCatalogProductIds
        ..clear()
        ..addAll(widget.initialCatalogProductIds);
    }

    _listenStorePlan();
  }

  // ==========================================================================
  // ESCUTA O PLANO DA LOJA
  // ==========================================================================

  void _listenStorePlan() {
    _storeSubscription = FirebaseFirestore.instance
        .collection('stores')
        .doc(widget.storeId)
        .snapshots()
        .listen(
          (snapshot) {
            if (!snapshot.exists) {
              if (mounted) {
                setState(() {
                  _isBusiness = false;
                  _planLoaded = true;
                });
              }

              return;
            }

            final data = snapshot.data() as Map<String, dynamic>;

            final type = data['subscriptionType']?.toString() ?? 'free';

            final status = data['subscriptionStatus']?.toString() ?? 'inactive';

            final business = type == 'business' && status == 'active';

            if (mounted) {
              setState(() {
                _isBusiness = business;

                _planLoaded = true;
              });
            }

            debugPrint('=== 📦 PRODUTOS / PLANO ===');

            debugPrint('Tipo: $type');

            debugPrint('Status: $status');

            debugPrint('Business: $business');

            debugPrint('============================');
          },
          onError: (error) {
            debugPrint('Erro ao consultar plano da loja: $error');

            if (mounted) {
              setState(() {
                _isBusiness = false;

                _planLoaded = true;
              });
            }
          },
        );
  }

  // ==========================================================================
  // DISPOSE
  // ==========================================================================

  @override
  void dispose() {
    _searchController.dispose();

    _storeSubscription?.cancel();

    super.dispose();
  }

  // ==========================================================================
  // ABRE O CADASTRO / EDIÇÃO
  // ==========================================================================

  void _showProductDialog({DocumentSnapshot? product}) async {
    if (product != null && (product.data() as Map<String, dynamic>)['productKind'] == 'variantParent') {
      await showDialog<void>(context: context, builder: (_) => VariantProductManagementDialog(
        storeId: widget.storeId, productId: product.id));
      return;
    }
    // Ainda não sabemos o plano.
    if (!_planLoaded) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Carregando informações da assinatura...'),
        ),
      );

      return;
    }

    final cadastral = widget.localCadastralEdit;
    if (product != null && cadastral != null &&
        !hasVariantProductMetadata(product.data() as Map<String, dynamic>)) {
      // Never fall through to V1 after selecting V2, including load/recovery
      // failures. Remote projects remain blocked even with injected access.
      if (!cadastral.isLocalEnabled ||
          FirebaseFirestore.instance.app.options.projectId != cadastral.projectId) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Edição cadastral local desabilitada neste ambiente.'),
        ));
        return;
      }
      final operation = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Operação local independente'),
          children: [
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'cadastro'),
              child: const Text('Editar cadastro')),
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'estoque'),
              child: const Text('Ajustar estoque')),
          ],
        ),
      );
      if (!mounted || operation == null) return;
      if (operation == 'estoque') {
        showDialog(
          context: context, barrierDismissible: false,
          builder: (ctx) => ProductStockEditDialog(
            access: cadastral, productId: product.id, storeId: widget.storeId,
          ),
        );
        return;
      }
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => ProductCadastralEditDialog(
          access: cadastral, productId: product.id, storeId: widget.storeId,
          isBusiness: _isBusiness,
          categories: FirebaseFirestore.instance.collection('stores')
              .doc(widget.storeId).collection('categories').snapshots()
              .map((snapshot) => cadastralCategoryOptions(snapshot.docs)),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ProductRegistrationDialog(
        storeId: widget.storeId,
        product: product,
        isBusiness: _isBusiness,
      ),
    );
  }

  // ==========================================================================
  // ARQUIVAR PRODUTO
  // ==========================================================================
  //
  // O produto NÃO é excluído fisicamente.
  //
  // A Cloud Function archiveProduct:
  // - valida Firebase Auth;
  // - valida role == admin;
  // - valida a loja do usuário;
  // - marca isArchived = true;
  // - grava archivedAt / archivedBy;
  // - registra auditLogs;
  // - preserva dados comerciais, estoque, lotes, imagem e dados fiscais.
  // ==========================================================================

  Future<void> _archiveProduct(String productId, String productName) async {
    String reason = '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Arquivar Produto?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'O produto "$productName" deixará de aparecer nas listas '
              'operacionais, mas seu cadastro e histórico serão preservados.',
            ),
            const SizedBox(height: 16),
            TextField(
              maxLines: 2,
              onChanged: (value) {
                reason = value.trim();
              },
              decoration: const InputDecoration(
                labelText: 'Motivo (opcional)',
                hintText: 'Ex.: produto fora de linha',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.archive_outlined),
            label: const Text('Arquivar'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'archiveProduct',
      );

      final response = await callable.call({
        'storeId': widget.storeId,
        'productId': productId,
        'reason': reason.isEmpty ? null : reason,
      });

      final responseData = response.data;
      final alreadyArchived =
          responseData is Map && responseData['alreadyArchived'] == true;

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              alreadyArchived
                  ? 'Este produto já estava arquivado.'
                  : '$productName foi arquivado com sucesso.',
            ),
            backgroundColor: Colors.green,
          ),
        );
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message ?? 'Não foi possível arquivar o produto.'),
            backgroundColor: Colors.red,
          ),
        );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('Erro ao arquivar produto: $e'),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final roleProvider = context.watch<UserRoleProvider>();
    final canArchiveProducts = roleProvider.canPerformCriticalActions;

    return Scaffold(
      extendBodyBehindAppBar: true,

      body: Stack(
        children: [
          const DynamicBackground(),

          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  children: [
                    _buildCustomHeader(isDarkMode, canArchiveProducts),

                    Expanded(
                      child: StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('stores')
                            .doc(widget.storeId)
                            .collection('products')
                            // F10 parents may omit name_lowercase; orderBy would hide them.
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          if (snapshot.hasError) {
                            return const Center(
                              child: Text('Ocorreu um erro.'),
                            );
                          }

                          // ---------------------------------------------------------
                          // COMPATIBILIDADE COM PRODUTOS LEGADOS
                          //
                          // Documentos antigos podem não possuir isArchived.
                          // Somente isArchived == true é considerado arquivado.
                          // ---------------------------------------------------------

                          final allProducts = (snapshot.data?.docs ?? []).where(
                            (doc) {
                              final data = doc.data() as Map<String, dynamic>;

                              return data['isArchived'] != true;
                            },
                          ).toList()..sort((a, b) {
                            final aData = a.data() as Map<String, dynamic>;
                            final bData = b.data() as Map<String, dynamic>;
                            final aName = '${aData['name_lowercase'] ?? aData['name'] ?? ''}'.toLowerCase();
                            final bName = '${bData['name_lowercase'] ?? bData['name'] ?? ''}'.toLowerCase();
                            final byName = aName.compareTo(bName);
                            return byName != 0 ? byName : a.id.compareTo(b.id);
                          });

                          final query = _searchController.text
                              .trim()
                              .toLowerCase();

                          final filteredProducts = allProducts.where((doc) {
                            final data = doc.data() as Map<String, dynamic>;

                            return matchesProductSearch(data, query);
                          }).toList();

                          if (filteredProducts.isEmpty) {
                            return Center(
                              child: Text(
                                _searchController.text.isEmpty
                                    ? 'Nenhum produto cadastrado.'
                                    : 'Nenhum produto encontrado.',
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.white70
                                      : Colors.black54,
                                  fontSize: 16,
                                ),
                              ),
                            );
                          }

                          return Column(
                            children: [
                              if (_isCatalogSelectionMode)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    8,
                                    0,
                                    8,
                                    8,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _showCatalogCategorySelector(
                                            allProducts,
                                          ),
                                      icon: const Icon(Icons.category_outlined),
                                      label: const Text('Categorias'),
                                    ),
                                  ),
                                ),

                              Expanded(
                                child: VariantCatalogSummaryBuilder(storeId: widget.storeId,
                                  productIds: [for (final doc in filteredProducts)
                                    if ((doc.data() as Map<String,dynamic>)['productKind'] == 'variantParent') doc.id],
                                  builder: (context, summaries) => LayoutBuilder(
                                  builder: (context, constraints) {
                                    if (constraints.maxWidth > 768) {
                                      return _buildProductDataTable(
                                        filteredProducts,
                                        isDarkMode,
                                        constraints,
                                        canArchiveProducts,
                                        summaries,
                                      );
                                    }

                                    return _buildProductListView(
                                      filteredProducts,
                                      isDarkMode,
                                      canArchiveProducts,
                                      summaries,
                                    );
                                  },
                                )),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),

      floatingActionButton: _isCatalogSelectionMode
          ? null
          : FloatingActionButton(
              onPressed: _planLoaded ? () => _showProductDialog() : null,
              tooltip: 'Adicionar Produto',
              child: _planLoaded
                  ? const Icon(Icons.add)
                  : const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
            ),
    );
  }

  // ==========================================================================
  // LISTA MOBILE
  // ==========================================================================

  Widget _buildProductListView(
    List<QueryDocumentSnapshot> products,
    bool isDarkMode,
    bool canArchiveProducts,
    Map<String, VariantCatalogSummary> summaries,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 80),
      itemCount: products.length,
      itemBuilder: (ctx, index) {
        final productDoc = products[index];

        final productData = productDoc.data() as Map<String, dynamic>;

        return _buildProductCard(
          productDoc,
          productData,
          isDarkMode,
          canArchiveProducts,
          summaries[productDoc.id],
        );
      },
    );
  }

  // ==========================================================================
  // TABELA DESKTOP / WEB
  // ==========================================================================

  Widget _buildProductDataTable(
    List<QueryDocumentSnapshot> products,
    bool isDarkMode,
    BoxConstraints constraints,
    bool canArchiveProducts,
    Map<String, VariantCatalogSummary> summaries,
  ) {
    final formatCurrency = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );

    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: DataTable(
          columnSpacing: 24,
          headingRowColor: MaterialStateProperty.all(
            Theme.of(context).splashColor,
          ),
          columns: [
            const DataColumn(label: Text('Produto')),
            const DataColumn(label: Text('Estoque (Mín.)'), numeric: true),
            const DataColumn(label: Text('Preço'), numeric: true),
            if (!_isCatalogSelectionMode)
              const DataColumn(label: Text('Ações')),
          ],
          rows: products.map((productDoc) {
            final productData = productDoc.data() as Map<String, dynamic>;

            final isVariantParent = productData['productKind'] == 'variantParent';
            final summary = isVariantParent ? summaries[productDoc.id] ?? const VariantCatalogSummary() : null;
            final imageUrl = isVariantParent ? summary!.imageUrl : productData['imageUrl'] as String?;

            final quantidade = isVariantParent ? summary!.quantity : (productData['quantidade'] as num? ?? 0).toInt();

            final minimumStock = (productData['minimumStock'] as num? ?? 0)
                .toInt();

            final price = (productData['price'] as num? ?? 0).toDouble();

            final bool needsRestock = isVariantParent ? quantidade == 0 : quantidade! <= minimumStock;

            final bool isCatalogAvailable = _isCatalogProductAvailable(
              productData,
            );

            final bool isSelected = _isCatalogProductSelected(productDoc.id);

            return DataRow(
              selected: _isCatalogSelectionMode && isSelected,
              onSelectChanged:
                  _isCatalogSelectionMode && (isCatalogAvailable || isSelected)
                  ? (_) => _toggleCatalogProduct(productDoc.id)
                  : null,
              color: MaterialStateProperty.resolveWith<Color?>((
                Set<MaterialState> states,
              ) {
                if (needsRestock) {
                  return Colors.red.withOpacity(0.2);
                }

                return null;
              }),
              cells: [
                DataCell(
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.grey.shade700,
                        backgroundImage: imageUrl != null && imageUrl.isNotEmpty
                            ? NetworkImage(imageUrl)
                            : null,
                        child: imageUrl == null || imageUrl.isEmpty
                            ? const Icon(
                                Icons.inventory_2,
                                color: Colors.white,
                                size: 20,
                              )
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(productData['name'] ?? 'Sem nome',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                          if (normalizeProductCod(productData['cod'] as String?).isNotEmpty)
                            Text('COD: ${productData['cod']}',
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),

                DataCell(
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (needsRestock)
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.redAccent,
                          size: 18,
                        ),
                      if (needsRestock) const SizedBox(width: 8),
                      Text(
                        isVariantParent ? summary!.stockLabel : '$quantidade ($minimumStock)',
                        style: TextStyle(
                          color: needsRestock ? Colors.red.shade800 : null,
                          fontWeight: needsRestock
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),

                DataCell(Text(isVariantParent ? summary!.priceLabel : formatCurrency.format(price))),

                if (!_isCatalogSelectionMode)
                  DataCell(
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.edit,
                            color: Colors.blueAccent,
                          ),
                          onPressed: () =>
                              _showProductDialog(product: productDoc),
                          tooltip: 'Editar',
                        ),
                        if (canArchiveProducts)
                          IconButton(
                            icon: Icon(
                              Icons.archive_outlined,
                              color: Colors.orange.shade700,
                            ),
                            onPressed: () => _archiveProduct(
                              productDoc.id,
                              productData['name']?.toString() ?? 'Produto',
                            ),
                            tooltip: 'Arquivar',
                          ),
                      ],
                    ),
                  ),
              ],
            );
          }).toList(),
        ),
      ),
      ),
    );
  }
  // ==========================================================================
  // CABEÇALHO
  // ==========================================================================

  Widget _buildCustomHeader(bool isDarkMode, bool canArchiveProducts) {
    final headerColor = isDarkMode ? Colors.white : Colors.black;

    final bool isMobileHeader = MediaQuery.of(context).size.width < 600;

    Widget buildBackButton() {
      return IconButton(
        tooltip: _isCatalogSelectionMode ? 'Cancelar seleção' : 'Voltar',
        icon: Icon(
          _isCatalogSelectionMode ? Icons.close : Icons.arrow_back,
          color: headerColor,
        ),
        onPressed: _isCatalogSelectionMode
            ? _cancelCatalogSelection
            : () => Navigator.of(context).pop(),
      );
    }

    Widget buildTitle() {
      return Text(
        _isCatalogSelectionMode ? 'Selecionar produtos' : 'Gerenciar Produtos',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: headerColor,
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      );
    }

    Widget buildContinueButton() {
      return FilledButton.icon(
        onPressed:
            _selectedCatalogProductCount > 0 &&
                _selectedCatalogProductCount <= 200
            ? () async {
                final result = await _showCreateCatalogDialog();

                if (result == null || !mounted) {
                  return;
                }

                final publicUrl = result['publicUrl']?.toString().trim() ?? '';

                await showCatalogCreatedDialog(
                  context: context,
                  publicUrl: publicUrl,
                  storeId: widget.storeId,
                );
              }
            : null,
        icon: const Icon(Icons.arrow_forward),
        label: const Text('Continuar'),
      );
    }

    Widget buildCatalogButton() {
      return IconButton(
        tooltip: 'Criar catálogo',
        icon: Icon(Icons.menu_book_outlined, color: headerColor),
        onPressed: _planLoaded ? _enterCatalogSelectionMode : null,
      );
    }

    Widget buildImportButton() {
      return IconButton(
        tooltip: 'Importar produtos',
        icon: Icon(Icons.upload_file_outlined, color: headerColor),
        onPressed: _planLoaded
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (ctx) => ProductImportScreen(
                      storeId: widget.storeId,
                      isBusiness: _isBusiness,
                    ),
                  ),
                );
              }
            : null,
      );
    }

    Widget buildArchivedButton() {
      return IconButton(
        tooltip: 'Produtos arquivados',
        icon: Icon(Icons.archive_outlined, color: headerColor),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) =>
                  ArchivedProductsScreen(storeId: widget.storeId),
            ),
          );
        },
      );
    }

    Widget buildBusinessBadge() {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.deepPurple.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text(
          'BUSINESS',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.deepPurple,
          ),
        ),
      );
    }

    Widget buildDesktopTopRow() {
      return Row(
        children: [
          buildBackButton(),

          Expanded(child: buildTitle()),

          if (_isCatalogSelectionMode)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '$_selectedCatalogProductCount '
                '${_selectedCatalogProductCount == 1 ? 'selecionado' : 'selecionados'}',
                style: TextStyle(
                  color: headerColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

          if (_isCatalogSelectionMode)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: buildContinueButton(),
            ),

          if (!_isCatalogSelectionMode) buildCatalogButton(),

          if (!_isCatalogSelectionMode) buildImportButton(),

          if (!_isCatalogSelectionMode && canArchiveProducts)
            buildArchivedButton(),

          if (!_isCatalogSelectionMode && _isBusiness)
            buildBusinessBadge()
          else if (!_isCatalogSelectionMode)
            const SizedBox(width: 8),
        ],
      );
    }

    Widget buildMobileHeader() {
      return Column(
        children: [
          Row(
            children: [
              buildBackButton(),
              const SizedBox(width: 4),
              Expanded(child: buildTitle()),
            ],
          ),

          const SizedBox(height: 4),

          if (_isCatalogSelectionMode)
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$_selectedCatalogProductCount '
                      '${_selectedCatalogProductCount == 1 ? 'selecionado' : 'selecionados'}',
                      style: TextStyle(
                        color: headerColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  buildContinueButton(),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 48, right: 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    buildCatalogButton(),
                    buildImportButton(),
                    if (canArchiveProducts) buildArchivedButton(),
                    if (_isBusiness) buildBusinessBadge(),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
      child: Column(
        children: [
          if (isMobileHeader) buildMobileHeader() else buildDesktopTopRow(),

          const SizedBox(height: 8),

          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() {}),
            style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
            decoration: InputDecoration(
              hintText: 'Buscar por nome ou COD...',
              hintStyle: TextStyle(
                color: isDarkMode ? Colors.white70 : Colors.black54,
              ),
              prefixIcon: Icon(
                Icons.search,
                color: isDarkMode ? Colors.white70 : Colors.black54,
              ),
              filled: true,
              fillColor: Theme.of(
                context,
              ).cardColor.withOpacity(isDarkMode ? 0.1 : 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
        ],
      ),
    );
  }
  // ==========================================================================
  // CARD MOBILE
  // ==========================================================================

  Widget _buildProductCard(
    DocumentSnapshot productDoc,
    Map<String, dynamic> productData,
    bool isDarkMode,
    bool canArchiveProducts,
    VariantCatalogSummary? variantSummary,
  ) {
    final isVariantParent = productData['productKind'] == 'variantParent';
    final summary = isVariantParent ? variantSummary ?? const VariantCatalogSummary() : null;
    final imageUrl = isVariantParent ? summary!.imageUrl : productData['imageUrl'] as String?;

    final quantidade = isVariantParent ? summary!.quantity : (productData['quantidade'] as num? ?? 0).toInt();

    final minimumStock = (productData['minimumStock'] as num? ?? 0).toInt();

    final bool needsRestock = isVariantParent ? quantidade == 0 : quantidade! <= minimumStock;

    final bool isCatalogAvailable = _isCatalogProductAvailable(productData);

    final bool isSelected = _isCatalogProductSelected(productDoc.id);

    // Verifica apenas para mostrar um pequeno indicador.
    final fiscal = productData['fiscal'];

    final bool hasFiscalData =
        fiscal is Map &&
        fiscal['ncm'] != null &&
        fiscal['ncm'].toString().isNotEmpty;

    return Card(
      color: _isCatalogSelectionMode && isSelected
          ? Colors.deepPurple.withOpacity(isDarkMode ? 0.28 : 0.10)
          : isDarkMode
          ? Colors.black.withOpacity(0.6)
          : Colors.white.withOpacity(0.8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: _isCatalogSelectionMode && isSelected
              ? Colors.deepPurple
              : needsRestock
              ? Colors.redAccent.withOpacity(0.8)
              : Colors.transparent,
          width: 2,
        ),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: ListTile(
        onTap: _isCatalogSelectionMode && (isCatalogAvailable || isSelected)
            ? () => _toggleCatalogProduct(productDoc.id)
            : null,
        contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        leading: CircleAvatar(
          radius: 25,
          backgroundColor: Colors.grey.shade700,
          backgroundImage: imageUrl != null && imageUrl.isNotEmpty
              ? NetworkImage(imageUrl)
              : null,
          child: imageUrl == null || imageUrl.isEmpty
              ? const Icon(Icons.inventory_2, color: Colors.white)
              : null,
        ),
        title: Text(
          productData['name'] ?? 'Sem nome',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (normalizeProductCod(productData['cod'] as String?).isNotEmpty)
              Text('COD: ${productData['cod']}'),
            Text(
              isVariantParent ? summary!.stockLabel : 'Em estoque: $quantidade (Mín: $minimumStock)',
              style: TextStyle(
                color: needsRestock
                    ? Colors.amber.shade600
                    : Theme.of(context).textTheme.bodySmall?.color,
                fontWeight: needsRestock ? FontWeight.bold : FontWeight.normal,
              ),
            ),

            if (isVariantParent) Text(summary!.priceLabel),
            if (_isCatalogSelectionMode && !isCatalogAvailable)
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Text(
                  'Indisponível para catálogo',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

            // Somente Business vê indicação fiscal.
            if (_isBusiness)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  hasFiscalData
                      ? 'Fiscal configurado ✓'
                      : 'Dados fiscais pendentes',
                  style: TextStyle(
                    fontSize: 11,
                    color: hasFiscalData ? Colors.green : Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        trailing: _isCatalogSelectionMode
            ? Checkbox(
                value: isSelected,
                onChanged: isCatalogAvailable || isSelected
                    ? (_) => _toggleCatalogProduct(productDoc.id)
                    : null,
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (needsRestock)
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.redAccent,
                    ),

                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blueAccent),
                    onPressed: () => _showProductDialog(product: productDoc),
                  ),

                  if (canArchiveProducts)
                    IconButton(
                      tooltip: 'Arquivar',
                      icon: Icon(
                        Icons.archive_outlined,
                        color: Colors.orange.shade700,
                      ),
                      onPressed: () => _archiveProduct(
                        productDoc.id,
                        productData['name']?.toString() ?? 'Produto',
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
