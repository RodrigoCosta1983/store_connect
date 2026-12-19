import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'product_label_data.dart';
import 'product_label_document.dart';

class PrinterStatus {
  final String state, alias, method;
  final String? name, address;
  final ProductLabelFormat format;

  PrinterStatus(Map<String, dynamic> values)
    : state = values['state'] as String? ?? 'disconnected',
      alias = values['alias'] as String? ?? '',
      method = values['method'] as String? ?? 'conventional',
      name = values['name'] as String?,
      address = values['address'] as String?,
      format = ProductLabelFormat.values.firstWhere(
        (format) => format.name == values['format'],
        orElse: () => ProductLabelFormat.mm50x30,
      );

  bool get configured => address != null;
  bool get connected => configured && state == 'connected';
  String get displayName =>
      alias.isNotEmpty ? alias : name ?? 'impressora Bluetooth';
  String get stateLabel => switch (state) {
    'connecting' => 'Conectando',
    'connected' => 'Conectada',
    'failed' => 'Falha de conexão',
    _ => 'Desconectada',
  };
}

/// The SDK profile is fixed by the HML build and is independent of device name.
class GoldenSkyHmlPrinter {
  static const _enabled = bool.fromEnvironment('GOLDENSKY_PROD');
  static const _channel = MethodChannel('store_connect/goldensky_hml');

  static bool get available =>
      _enabled && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Map<String, dynamic> _args(LabelScope scope) {
    if (!available || !(scope.projectId == 'store-connect-app' && scope.uid.isNotEmpty && scope.storeId.isNotEmpty))
      throw StateError('Impressão Bluetooth indisponível.');
    final encoded = base64Url.encode(
      utf8.encode(jsonEncode([scope.uid, scope.storeId])),
    );
    return {'scope': encoded.replaceAll('=', '')};
  }

  static Future<List<Map<String, dynamic>>> devices(LabelScope scope) async {
    final list =
        await _channel.invokeListMethod<dynamic>('devices', _args(scope)) ??
        const [];
    return list.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  static Future<void> select(LabelScope scope, String address) => _channel
      .invokeMethod<void>('select', {..._args(scope), 'address': address});

  static Future<PrinterStatus> status(LabelScope scope) async => PrinterStatus(
    await _channel.invokeMapMethod<String, dynamic>('status', _args(scope)) ??
        {},
  );

  static Future<void> configure(
    LabelScope scope, {
    required String alias,
    required String method,
    required ProductLabelFormat format,
  }) => _channel.invokeMethod<void>('configure', {
    ..._args(scope),
    'alias': alias,
    'method': method,
    'format': format.name,
  });

  static Future<void> connect(LabelScope scope) =>
      _channel.invokeMethod<void>('connect', _args(scope));

  static Future<void> disconnect(LabelScope scope) =>
      _channel.invokeMethod<void>('disconnect', _args(scope));

  static Future<void> send(LabelScope scope, Uint8List pdf, int count) async {
    final result = await _channel.invokeMapMethod<String, dynamic>('send', {
      ..._args(scope),
      'pdf': pdf,
      'count': count,
    });
    if (result?['status'] != 'sent')
      throw StateError('Resultado do envio incerto.');
  }
}
