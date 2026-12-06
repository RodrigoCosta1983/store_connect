import 'package:flutter/material.dart';
import '../services/product_code_scanner.dart';

void fillCodSearch(
  TextEditingController controller,
  String code,
  ValueChanged<String> onChanged,
) {
  controller.value = TextEditingValue(
    text: code,
    selection: TextSelection.collapsed(offset: code.length),
  );
  onChanged(code);
}

Widget? productCodeScanAction({
  required String storeId,
  required String? Function() currentScope,
  required ValueChanged<String> onCode,
  ProductCodeScanner? scanner,
}) => cameraCodeScannerEnabledForStore(storeId)
    ? ProductCodeScanButton(
        storeId: storeId,
        currentScope: currentScope,
        onCode: onCode,
        scanner: scanner,
      )
    : null;

class ProductCodeScanButton extends StatefulWidget {
  final String storeId;
  final String? Function() currentScope;
  final ValueChanged<String> onCode;
  final ProductCodeScanner? scanner;
  const ProductCodeScanButton({
    super.key,
    required this.storeId,
    required this.currentScope,
    required this.onCode,
    this.scanner,
  });
  @override
  State<ProductCodeScanButton> createState() => _CodeScanButtonState();
}

class _CodeScanButtonState extends State<ProductCodeScanButton> {
  late final ProductCodeScanner scanner;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    scanner = widget.scanner ?? ProductCodeScanner(storeId: widget.storeId);
  }

  @override
  void dispose() {
    scanner.dispose();
    super.dispose();
  }

  Future<void> read() async {
    if (busy) return;
    setState(() => busy = true);
    final result = await scanner.scan(
      currentScope: () => mounted ? widget.currentScope() : null,
      apply: (code) {
        if (mounted) widget.onCode(code);
      },
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (result.message != null)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message!)));
  }

  @override
  Widget build(BuildContext context) =>
      !cameraCodeScannerEnabledForStore(widget.storeId)
      ? const SizedBox.shrink()
      : IconButton(
          key: const ValueKey('scan-product-cod'),
          tooltip: 'Pesquisar COD da etiqueta pela câmera',
          onPressed: busy ? null : read,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.document_scanner_outlined),
        );
}
