import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/sale_order_model.dart';
import '../services/pdf_receipt_service.dart';

/// Presentation only. Call only after the original online sale is confirmed.
class PostSaleReceiptPrompt {
  PostSaleReceiptPrompt({
    Future<SaleOrder> Function(String storeId, String saleId)? loadSavedSale,
    Future<void> Function(SaleOrder)? printReceipt,
    VoidCallback? onActivityChanged,
    this.prefetchSavedSale = false,
    this.canPrefetch,
  }) : _load = loadSavedSale ?? _loadFromServer,
       _print = printReceipt ?? PdfReceiptService().viewThermalPdf,
       _onActivityChanged = onActivityChanged;

  // Optional HML optimization: read-only work, never a commercial side effect.
  final bool prefetchSavedSale;
  final bool Function()? canPrefetch;
  final Future<SaleOrder> Function(String, String) _load;
  final Future<void> Function(SaleOrder) _print;
  final Set<String> _offered = {};
  bool _busy = false;
  bool get isOffering => _busy;
  final VoidCallback? _onActivityChanged;
  void _changed() {
    try { _onActivityChanged?.call(); } catch (_) { /* UI cannot reject a sale. */ }
  }

  static Future<SaleOrder> _loadFromServer(String storeId, String saleId) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('stores').doc(storeId).collection('sales').doc(saleId)
        .get(const GetOptions(source: Source.server));
    if (!snapshot.exists || snapshot.metadata.hasPendingWrites ||
        snapshot.metadata.isFromCache || snapshot.id != saleId ||
        snapshot.data()?['storeId'] != storeId) {
      throw StateError('saved-sale-not-confirmed');
    }
    return SaleOrder.fromFirestore(snapshot);
  }

  Future<void> offer(
    BuildContext context, {
    required String storeId,
    required String saleId,
    required bool serverConfirmed,
    bool Function()? isCurrent,
  }) async {
    if (!serverConfirmed || storeId.isEmpty || saleId.isEmpty ||
        !context.mounted || _busy || _offered.contains('$storeId/$saleId')) {
      return;
    }
    var stage = 'dialog';
    bool current() => context.mounted && (isCurrent?.call() ?? true);
    try {
      if (!current()) return;
      _busy = true;
      _changed();
      _offered.add('$storeId/$saleId');
      // Capture failures without unhandled asynchronous errors if the operator
      // declines printing or leaves the screen. No retry and no durable work.
      final Future<SaleOrder?>? prepared = prefetchSavedSale && (canPrefetch?.call() ?? true)
          ? Future<SaleOrder>.sync(() => _load(storeId, saleId)).then<SaleOrder?>(
              (order) => current() ? order : null, onError: (Object _) => null)
          : null;
      var chosen = false;
      final printNow = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          void choose(bool value) {
            if (chosen) return;
            chosen = true;
            Navigator.of(dialogContext).pop(value);
          }
          return PostSaleReceiptDialog(
            onPrint: () => choose(true),
            onFinish: () => choose(false),
          );
        },
      );
      if (printNow != true || !current()) return;
      stage = 'server-read';
      final order = prepared == null ? await _load(storeId, saleId) : await prepared;
      if (order == null) throw StateError('saved-sale-not-confirmed');
      if (!current()) return;
      if (order.id != saleId || order.storeId != storeId) {
        throw StateError('receipt-scope-mismatch');
      }
      stage = 'print';
      await _print(order);
    } catch (error) {
      // Never bubble a printing/UI error into the commercial checkout catch.
      final code = error is FirebaseException ? error.code : error.runtimeType;
      debugPrint('Post-sale receipt: stage=$stage code=$code');
      if (context.mounted) {
        try {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
            content: Text('A venda foi concluída. Não foi possível abrir o cupom. '
                'Você pode reimprimir pelo histórico de vendas.'),
          ));
        } catch (_) {
          // The sale remains confirmed even if its feedback route has closed.
        }
      }
    } finally {
      _busy = false;
      _changed();
    }
  }
}

/// Visual surface only. The caller owns confirmation and both guarded choices.
class PostSaleReceiptDialog extends StatelessWidget {
  const PostSaleReceiptDialog({super.key, required this.onPrint, required this.onFinish});

  final VoidCallback onPrint;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    const foreground = Color(0xFFF5F6F8);
    const secondary = Color(0xFFB8BEC8);
    const success = Color(0xFF4ADE80);
    const divider = Divider(color: Color(0xFF3A3E46), thickness: 1, height: 32);
    return Dialog(
      backgroundColor: const Color(0xFF151619),
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFF363B43)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.check_circle, color: success, size: 58,
                semanticLabel: 'Venda registrada com sucesso'),
              const SizedBox(height: 16),
              Semantics(header: true, child: const Text('Venda concluída!',
                textAlign: TextAlign.center,
                style: TextStyle(color: foreground, fontSize: 26, fontWeight: FontWeight.w700))),
              const SizedBox(height: 8),
              const Text('A venda foi registrada com sucesso.', textAlign: TextAlign.center,
                style: TextStyle(color: secondary, fontSize: 15, height: 1.4)),
              divider,
              const Text('Deseja imprimir o cupom?', textAlign: TextAlign.center,
                style: TextStyle(color: foreground, fontSize: 19, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              const Text('Cupom de venda não fiscal', textAlign: TextAlign.center,
                style: TextStyle(color: secondary, fontSize: 14)),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: onPrint,
                icon: const Icon(Icons.print_outlined, size: 22),
                label: const Text('Imprimir cupom', textAlign: TextAlign.center),
                style: FilledButton.styleFrom(
                  foregroundColor: foreground,
                  backgroundColor: const Color(0xFF2C3138),
                  minimumSize: const Size.fromHeight(52),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 16, fontWeight: FontWeight.w600),
                  side: const BorderSide(color: Color(0xFF505966)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              divider,
              TextButton.icon(
                onPressed: onFinish,
                icon: const Icon(Icons.check, size: 22),
                label: const Text('Não, finalizar', textAlign: TextAlign.center),
                style: TextButton.styleFrom(
                  foregroundColor: foreground,
                  minimumSize: const Size.fromHeight(48),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 16, fontWeight: FontWeight.w500),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
