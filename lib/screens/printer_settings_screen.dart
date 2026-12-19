import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../services/goldensky_hml_printer.dart';
import '../services/product_label_access.dart';
import '../services/product_label_data.dart';
import '../services/product_label_document.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({
    super.key,
    required this.verifyScope,
    this.printConventional,
  });

  final Future<LabelScope> Function() verifyScope;
  final Future<void> Function(Uint8List, ProductLabelFormat)? printConventional;

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  final _alias = TextEditingController();
  LabelScope? _scope;
  PrinterStatus? _status;
  Timer? _timer;
  String _method = 'conventional';
  ProductLabelFormat _format = ProductLabelFormat.mm50x30;
  String? _message;
  bool _busy = false;
  bool _reading = false;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => unawaited(_read()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _alias.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final scope = await widget.verifyScope();
      final status = await GoldenSkyHmlPrinter.status(scope);
      if (!mounted) return;
      setState(() {
        _scope = scope;
        _status = status;
        _alias.text = status.alias;
        _method = status.method;
        _format = status.format;
      });
    } catch (e) {
      if (mounted) setState(() => _message = labelError(e));
    }
  }

  Future<void> _read() async {
    final scope = _scope;
    if (scope == null || _reading || _busy) return;
    _reading = true;
    try {
      final status = await GoldenSkyHmlPrinter.status(scope);
      if (mounted && !_busy) setState(() => _status = status);
    } on PlatformException {
      if (mounted && !_busy) setState(() => _status = null);
    } finally {
      _reading = false;
    }
  }

  Future<void> _act(
    Future<void> Function(LabelScope) action, {
    bool connecting = false,
  }) async {
    final scope = _scope;
    if (scope == null || _busy) return;
    setState(() {
      _busy = true;
      _connecting = connecting;
      _message = null;
    });
    try {
      if (!(await widget.verifyScope()).same(scope)) {
        throw const FormatException(
          'Sessão de impressão alterada. Abra a configuração novamente.',
        );
      }
      if (mounted) await action(scope);
    } catch (e) {
      if (mounted) {
        setState(
          () => _message = e is PlatformException
              ? e.message ?? e.code
              : labelError(e),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _connecting = false;
        });
        await _read();
      }
    }
  }

  Future<void> _select(LabelScope scope) async {
    final devices = await GoldenSkyHmlPrinter.devices(scope);
    if (!mounted) return;
    if (devices.isEmpty)
      throw const FormatException('Nenhuma impressora Bluetooth pareada.');
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Impressoras pareadas'),
        children: [
          for (final device in devices)
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(context, device['address'] as String),
              child: Text(
                "${device['name']} · ${device['address']}"
                "${device['selected'] == true ? ' · selecionada' : ''}",
              ),
            ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    await GoldenSkyHmlPrinter.select(scope, choice);
    final status = await GoldenSkyHmlPrinter.status(scope);
    if (mounted) setState(() => _alias.text = status.alias);
  }

  Future<void> _printTest(LabelScope scope) async {
    final status = await GoldenSkyHmlPrinter.status(scope);
    final native = _method == 'bluetooth';
    if (native &&
        (!status.connected || _format != ProductLabelFormat.mm50x30)) {
      throw const FormatException(
        'Conecte a impressora e selecione 50 × 30 mm para o teste Bluetooth.',
      );
    }
    if (!mounted) return;
    final target = native ? status.displayName : 'impressão convencional';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Imprimir etiqueta de teste?'),
        content: Text(
          'Será enviada uma etiqueta sintética (${_format.title}) para $target.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Imprimir teste'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    if (!(await widget.verifyScope()).same(scope)) {
      throw const FormatException('Sessão de impressão alterada.');
    }
    final data = ProductLabelData(
      scope: scope,
      productId: 'printer-test',
      storeName: 'Store&Connect',
      name: 'Etiqueta de teste',
      cod: 'TESTE001',
      priceCents: 100,
    );
    final bytes = await ProductLabelDocument.generate(
      data,
      ProductLabelOptions(format: _format, showPrice: false),
    );
    if (!mounted) return;
    if (native) {
      await GoldenSkyHmlPrinter.send(scope, bytes, 1);
      if (mounted)
        setState(
          () => _message = 'Envio concluído. Confira a etiqueta na impressora.',
        );
    } else if (widget.printConventional != null) {
      await widget.printConventional!(bytes, _format);
    } else {
      await Printing.layoutPdf(
        name: 'Etiqueta de teste',
        format: _format.page,
        dynamicLayout: false,
        onLayout: (_) => bytes,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final enabled = _scope != null && !_busy;
    final configured = status?.configured ?? false;
    final connected = status?.connected ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Impressoras e etiquetas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_scope == null && _message == null)
            const LinearProgressIndicator(),
          DropdownButtonFormField<String>(
            value: _method,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Método de impressão preferencial',
            ),
            items: const [
              DropdownMenuItem(
                value: 'conventional',
                child: Text('Impressão convencional'),
              ),
              DropdownMenuItem(
                value: 'bluetooth',
                child: Text('Impressão direta Bluetooth'),
              ),
            ],
            onChanged: enabled
                ? (value) => setState(() => _method = value!)
                : null,
          ),
          const SizedBox(height: 8),
          Text(
            'Perfil homologado em HML: GS-MTP260 / EY-260 · ESC/POS · 50 × 30 mm.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (configured) ...[
            Text(
              status!.displayName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text('${status.name ?? 'Bluetooth'} · ${status.address}'),
            Text(_connecting ? 'Conectando' : status.stateLabel),
          ] else
            const Text('Nenhuma impressora Bluetooth configurada.'),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: enabled ? () => _act(_select) : null,
                child: Text(
                  configured ? 'Trocar impressora' : 'Selecionar impressora',
                ),
              ),
              if (configured)
                TextButton(
                  onPressed: enabled
                      ? () => _act(
                          connected
                              ? GoldenSkyHmlPrinter.disconnect
                              : GoldenSkyHmlPrinter.connect,
                          connecting: !connected,
                        )
                      : null,
                  child: Text(
                    connected
                        ? 'Desconectar impressora'
                        : 'Conectar impressora',
                  ),
                ),
            ],
          ),
          TextField(
            controller: _alias,
            enabled: enabled && configured,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Nome personalizado (opcional)',
            ),
          ),
          DropdownButtonFormField<ProductLabelFormat>(
            value: _format,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Formato preferencial de etiqueta',
            ),
            items: [
              for (final format in ProductLabelFormat.values)
                DropdownMenuItem(value: format, child: Text(format.title)),
            ],
            onChanged: enabled
                ? (value) => setState(() => _format = value!)
                : null,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: enabled
                ? () => _act(
                    (scope) => GoldenSkyHmlPrinter.configure(
                      scope,
                      alias: _alias.text,
                      method: _method,
                      format: _format,
                    ),
                  )
                : null,
            child: const Text('Salvar preferências'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: enabled ? () => _act(_printTest) : null,
            child: const Text('Imprimir etiqueta de teste'),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_message!),
            ),
        ],
      ),
    );
  }
}
