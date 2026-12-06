import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../services/product_label_access.dart';
import '../services/product_label_document.dart';

typedef LabelOutput = Future<void> Function(Uint8List, ProductLabelOptions);

class ProductLabelDialog extends StatefulWidget {
  final Future<ProductLabelBundle> Function() load;
  final LabelOutput? printDocument, exportDocument;
  final Widget Function(Uint8List)? preview;
  const ProductLabelDialog({
    super.key,
    required this.load,
    this.printDocument,
    this.exportDocument,
    this.preview,
  });
  @override
  State<ProductLabelDialog> createState() => _ProductLabelDialogState();
}

class _ProductLabelDialogState extends State<ProductLabelDialog> {
  final quantity = TextEditingController(text: '1');
  ProductLabelFormat format = ProductLabelFormat.mm50x30;
  ProductLabelIdentification identification =
      ProductLabelIdentification.automatic;
  bool showPrice = true, busy = false;
  int generation = 0;
  ProductLabelBundle? bundle;
  Uint8List? bytes;
  String? error;
  ProductLabelOptions? options;
  ProductLabelFormat? get suggestedFormat => bundle == null
      ? null
      : ProductLabelDocument.suggestedFormat(bundle!.data.cod);
  bool get incompatibleFormat =>
      identification == ProductLabelIdentification.code128 &&
      bundle != null &&
      !ProductLabelDocument.compatibleFormats(
        bundle!.data.cod,
      ).contains(format);
  String get countSummary {
    final q = int.tryParse(quantity.text);
    return q != null && q >= 1 && q <= 100
        ? 'Quantidade selecionada: $q · Serão geradas $q ${q == 1 ? 'etiqueta' : 'etiquetas'} ($q ${q == 1 ? 'página' : 'páginas'}).'
        : 'Informe uma quantidade inteira de 1 a 100 etiquetas.';
  }

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    generation++;
    quantity.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (busy) return;
    setState(() {
      busy = true;
      bytes = null;
      bundle = null;
      error = null;
    });
    try {
      final b = await widget.load();
      if (mounted) bundle = b;
    } catch (e) {
      if (mounted) setState(() => error = labelError(e));
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (error == null) await regenerate();
      }
    }
  }

  Future<void> regenerate() async {
    final token = ++generation;
    setState(() {
      bytes = null;
      options = null;
      error = null;
    });
    try {
      final q = int.tryParse(quantity.text);
      if (q == null)
        throw const FormatException(
          'Informe uma quantidade inteira entre 1 e 100.',
        );
      final o = ProductLabelOptions(
        format: format,
        quantity: q,
        showPrice: showPrice,
        identification: identification,
      );
      if (bundle == null)
        throw const FormatException(
          'Atualize os dados antes de gerar a etiqueta.',
        );
      final result = await ProductLabelDocument.generate(bundle!.data, o);
      if (mounted && token == generation)
        setState(() {
          bytes = result;
          options = o;
        });
    } catch (e) {
      if (mounted && token == generation) setState(() => error = labelError(e));
    }
  }

  Future<void> output(bool exporting) async {
    if (busy || bytes == null || options == null || bundle == null) return;
    final frozen = bytes!, o = options!, token = generation, b = bundle!;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await b.verify();
      if (!mounted || token != generation || !identical(bundle, b)) return;
      final action = exporting ? widget.exportDocument : widget.printDocument;
      if (action != null) {
        await action(frozen, o);
      } else if (exporting) {
        await Printing.sharePdf(
          bytes: frozen,
          filename: 'etiqueta-produto.pdf',
        );
      } else {
        await Printing.layoutPdf(
          name: 'Etiqueta ${b.data.cod}',
          format: o.format.page,
          dynamicLayout: false,
          onLayout: (_) => frozen,
        );
      }
    } catch (e) {
      if (mounted)
        setState(() {
          error = labelError(e);
          bytes = null;
          options = null;
        });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget frozenPreview(Uint8List frozen, ProductLabelFormat frozenFormat) =>
      PdfPreview(
        key: ValueKey(generation),
        build: (_) => frozen,
        initialPageFormat: frozenFormat.page,
        canChangePageFormat: false,
        canChangeOrientation: false,
        allowPrinting: false,
        allowSharing: false,
        canDebug: false,
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Imprimir etiqueta'),
    content: SizedBox(
      width: 620,
      height: MediaQuery.sizeOf(context).height * .64,
      child: SingleChildScrollView(
        child: Column(
          children: [
            if (bundle != null)
              Text(
                '${bundle!.data.name} — ${bundle!.data.cod}${bundle!.data.attributes.isEmpty ? '' : '\n${bundle!.data.attributes}'}',
                textAlign: TextAlign.center,
              ),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 115,
                  child: TextField(
                    key: const ValueKey('label-quantity'),
                    controller: quantity,
                    enabled: !busy,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Quantidade'),
                    onChanged: (_) => regenerate(),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: DropdownButton<ProductLabelIdentification>(
                    key: const ValueKey('label-identification'),
                    isExpanded: true,
                    value: identification,
                    onChanged: busy
                        ? null
                        : (v) {
                            if (v != null) {
                              setState(() => identification = v);
                              regenerate();
                            }
                          },
                    items: ProductLabelIdentification.values
                        .map(
                          (v) =>
                              DropdownMenuItem(value: v, child: Text(v.title)),
                        )
                        .toList(),
                  ),
                ),
                DropdownButton<ProductLabelFormat>(
                  key: const ValueKey('label-format'),
                  value: format,
                  onChanged: busy
                      ? null
                      : (v) {
                          if (v != null) {
                            setState(() => format = v);
                            regenerate();
                          }
                        },
                  items: ProductLabelFormat.values
                      .map(
                        (v) => DropdownMenuItem(value: v, child: Text(v.title)),
                      )
                      .toList(),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: showPrice,
                      onChanged: busy
                          ? null
                          : (v) {
                              setState(() => showPrice = v!);
                              regenerate();
                            },
                    ),
                    const Text('Com preço'),
                  ],
                ),
              ],
            ),
            const Text(
              'Uma página por etiqueta. Imprimir em tamanho real (100%). Formato físico sujeito à impressora.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
            Text(
              countSummary,
              key: const ValueKey('label-count-summary'),
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
            if (error != null)
              Text(
                error!,
                key: const ValueKey('label-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (options != null && bytes != null && bundle != null)
              Text(
                'Identificação utilizada: ${ProductLabelDocument.resolvedIdentification(bundle!.data, options!) == ProductLabelIdentification.qrCode ? 'QR Code' : 'Código de barras — Code 128'}',
                key: const ValueKey('label-identification-used'),
                textAlign: TextAlign.center,
              ),
            if (incompatibleFormat &&
                bundle != null &&
                ProductLabelDocument.qrFits(bundle!.data, format))
              TextButton(
                key: const ValueKey('label-use-qr'),
                onPressed: busy
                    ? null
                    : () {
                        setState(
                          () => identification =
                              ProductLabelIdentification.qrCode,
                        );
                        regenerate();
                      },
                child: Text('Usar QR Code em ${format.title}'),
              ),
            if (incompatibleFormat && suggestedFormat != null)
              TextButton(
                key: const ValueKey('label-use-suggested'),
                onPressed: busy
                    ? null
                    : () {
                        setState(() => format = suggestedFormat!);
                        regenerate();
                      },
                child: Text('Usar ${suggestedFormat!.title}'),
              ),
            if (busy) const LinearProgressIndicator(),
            SizedBox(
              height: MediaQuery.sizeOf(context).height * .32,
              child: bytes == null
                  ? const Center(child: Text('Prévia indisponível'))
                  : widget.preview?.call(bytes!) ??
                        frozenPreview(bytes!, format),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Fechar'),
      ),
      TextButton(
        key: const ValueKey('label-refresh'),
        onPressed: busy ? null : refresh,
        child: const Text('Atualizar dados'),
      ),
      TextButton(
        key: const ValueKey('label-export'),
        onPressed: busy || bytes == null ? null : () => output(true),
        child: const Text('Exportar PDF'),
      ),
      FilledButton.icon(
        key: const ValueKey('label-print'),
        onPressed: busy || bytes == null ? null : () => output(false),
        icon: const Icon(Icons.print),
        label: const Text('Imprimir'),
      ),
    ],
  );
}

Future<void> showSimpleProductLabel(
  BuildContext context,
  String storeId,
  String productId,
) async {
  if (!productLabelsEnabledForStore(storeId)) return;
  await showDialog<void>(
    context: context,
    builder: (_) =>
        ProductLabelDialog(load: () => loadSimpleLabel(storeId, productId)),
  );
}

Future<void> showVariantProductLabel(
  BuildContext context,
  String storeId,
  String productId,
  String variantId,
  Map<String, dynamic> loaded,
  Future<Map<String, dynamic>> Function() readState,
) async {
  if (!productLabelsEnabledForStore(storeId)) return;
  Map<String, dynamic>? initial = loaded;
  await showDialog<void>(
    context: context,
    builder: (_) => ProductLabelDialog(
      load: () async {
        final state = initial ?? await readState();
        initial = null;
        return loadVariantLabel(
          storeId,
          productId,
          variantId,
          state,
          readState,
        );
      },
    ),
  );
}
