import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/product_model.dart';
import '../providers/cart_provider.dart';
import '../services/product_label_data.dart';
import '../services/product_label_access.dart';
import '../services/product_code_lookup.dart';
import '../services/f11_catalog_source.dart';
import '../services/variant_sale.dart';

class ProductCodeEntry extends StatefulWidget {
  final String storeId;
  final Future<CodCatalogPort> Function(String)? sourceFactory;
  final Future<VariantSaleAccess> Function(String)? variantFactory;
  final Future<VariantSaleChoice> Function(CodCandidate, LabelScope)? quote;
  const ProductCodeEntry({
    super.key,
    required this.storeId,
    this.sourceFactory,
    this.variantFactory,
    this.quote,
  });
  @override
  State<ProductCodeEntry> createState() => _ProductCodeEntryState();
}

class _ProductCodeEntryState extends State<ProductCodeEntry> {
  final input = TextEditingController();
  CodCatalogPort? source;
  String? error;
  bool busy = false;
  int opening = 0;
  @override
  void initState() {
    super.initState();
    unawaited(open());
  }

  Future<void> open() async {
    final token = ++opening, storeId = widget.storeId;
    try {
      final s = await (widget.sourceFactory ?? F11CatalogSource.open)(
        widget.storeId,
      );
      if (!mounted || opening != token || widget.storeId != storeId) {
        await s.close();
        return;
      }
      source = s;
      s.addListener(changed);
      setState(() {});
    } catch (e) {
      if (mounted && opening == token) setState(() => error = labelError(e));
    }
  }

  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ProductCodeEntry old) {
    super.didUpdateWidget(old);
    if (old.storeId != widget.storeId) {
      final s = source;
      source = null;
      s?.removeListener(changed);
      if (s != null) unawaited(s.close());
      input.clear();
      error = null;
      unawaited(open());
    }
  }

  @override
  void dispose() {
    input.dispose();
    final s = source;
    s?.removeListener(changed);
    if (s != null) unawaited(s.close());
    super.dispose();
  }

  Future<VariantSaleChoice> quote(CodCandidate c, LabelScope scope) async {
    if (widget.quote != null) return widget.quote!(c, scope);
    final owner = await (widget.variantFactory ?? VariantSaleAccess.open)(
      widget.storeId,
    );
    try {
      if (owner.scope['projectId'] != scope.projectId ||
          owner.scope['uid'] != scope.uid ||
          owner.scope['storeId'] != scope.storeId)
        throw const FormatException('Cotação de outra sessão.');
      final result = await owner.choices(c.productId);
      final rows = (result['variants'] as List)
          .whereType<Map>()
          .where((r) => r['variantId'] == c.variantId)
          .toList();
      if (rows.length != 1 ||
          rows.single['status'] != 'available' ||
          labelCod(rows.single['cod']) != c.cod.trim().toUpperCase())
        throw const FormatException(
          'Variante sem disponibilidade atual para este COD.',
        );
      return owner.choice(result, Map<String, dynamic>.from(rows.single));
    } finally {
      await owner.close();
    }
  }

  Future<void> submit(String value) async {
    if (busy || source == null) return;
    final s = source!, cart = context.read<CartProvider>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final scope = await s.checkScope();
      final candidate = await s.resolve(value);
      final generation = s.index.revision;
      final data = await s.readCurrent(candidate);
      s.index.requireUnchanged(generation, await s.checkScope());
      if (candidate.variantId == null) {
        ProductLabelData.simple(
          scope: scope,
          productId: candidate.productId,
          storeName: 'Leitura HML',
          product: data,
        );
        final product = Product.fromMap(candidate.productId, data);
        if (product.quantidade <= 0 ||
            (cart.simpleItems[product.id]?.quantity ?? 0) >= product.quantidade)
          throw const FormatException('Produto sem saldo disponível.');
        if (!mounted ||
            !identical(source, s) ||
            !identical(context.read<CartProvider>(), cart))
          return;
        cart.addItem(product);
      } else {
        final choice = await quote(candidate, scope);
        s.index.requireUnchanged(generation, await s.checkScope());
        if (choice.productId != candidate.productId ||
            choice.variantId != candidate.variantId ||
            choice.scope['projectId'] != scope.projectId ||
            choice.scope['uid'] != scope.uid ||
            choice.scope['storeId'] != scope.storeId)
          throw const FormatException('Cotação de outra identidade.');
        if (!mounted ||
            !identical(source, s) ||
            !identical(context.read<CartProvider>(), cart))
          return;
        cart.addVariant(choice);
      }
      input.clear();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item incluído pelo COD.')),
        );
    } catch (e) {
      if (mounted) setState(() => error = labelError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const ValueKey('f11-cod-entry'),
          controller: input,
          enabled: !busy && source != null,
          decoration: InputDecoration(
            isDense: true,
            labelText: 'Ler etiqueta por COD',
            hintText: 'COD exato + Enter (não é barcode de fabricante)',
            suffixIcon: busy
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: CircularProgressIndicator(),
                  )
                : IconButton(
                    tooltip: 'Consultar COD',
                    onPressed: source?.readyForInput == true
                        ? () => submit(input.text)
                        : null,
                    icon: const Icon(Icons.qr_code_scanner),
                  ),
          ),
          onSubmitted: submit,
        ),
        if (error != null)
          Text(
            error!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            key: const ValueKey('f11-cod-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (source?.readyForInput != true && error == null)
          const Text(
            'Aguardando sessão online para leitura por COD…',
            style: TextStyle(fontSize: 11),
          ),
      ],
    ),
  );
}
