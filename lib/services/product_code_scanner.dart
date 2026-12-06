import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../firebase/app_environment.dart';
import 'product_label_data.dart' show labelQrCod;
import 'product_label_availability.dart' show productLabelScopeAllowed;

bool productCodeScannerAvailable({
  required String projectId,
  required String storeId,
  required bool web,
  required TargetPlatform platform,
}) =>
    productLabelScopeAllowed(projectId, storeId) &&
    !web &&
    platform == TargetPlatform.android;
bool cameraCodeScannerEnabledForStore(String storeId) {
  try {
    return productCodeScannerAvailable(
      projectId: AppConfiguration.environment.projectId,
      storeId: storeId,
      web: kIsWeb,
      platform: defaultTargetPlatform,
    );
  } catch (_) {
    return false;
  }
}

enum CodeScanStatus {
  success,
  cancelled,
  invalid,
  busy,
  unavailable,
  playServices,
  permission,
  failed,
  sessionChanged,
}

class CodeScanResult {
  final CodeScanStatus status;
  final String? cod;
  const CodeScanResult(this.status, [this.cod]);
  String? get message => switch (status) {
    CodeScanStatus.success || CodeScanStatus.cancelled => null,
    CodeScanStatus.invalid =>
      'Código inválido para pesquisar um COD. Use a pesquisa manual.',
    CodeScanStatus.busy => 'Já existe uma leitura em andamento.',
    CodeScanStatus.unavailable =>
      'Scanner ainda indisponível. O módulo pode precisar ser baixado. Use a pesquisa manual.',
    CodeScanStatus.playServices =>
      'Google Play Services indisponível ou desatualizado. Use a pesquisa manual.',
    CodeScanStatus.permission =>
      'A câmera não foi autorizada para o Google Play Services. Use a pesquisa manual.',
    CodeScanStatus.sessionChanged =>
      'A sessão ou a pesquisa mudou. O código lido não foi aplicado.',
    CodeScanStatus.failed =>
      'Não foi possível ler o código. A pesquisa manual continua disponível.',
  };
}

/// Receives only text. No image, catalog query, cart operation or sale is involved.
class ProductCodeScanner {
  static const channel = MethodChannel('store_connect/product_code_scanner');
  final String storeId;
  final Future<Object?> Function()? _read;
  bool _busy = false, _disposed = false;
  int _generation = 0;
  ProductCodeScanner({required this.storeId, Future<Object?> Function()? read})
    : _read = read;
  Future<CodeScanResult> scan({
    required String? Function() currentScope,
    required void Function(String) apply,
  }) async {
    if (_disposed || !cameraCodeScannerEnabledForStore(storeId))
      return const CodeScanResult(CodeScanStatus.unavailable);
    if (_busy) return const CodeScanResult(CodeScanStatus.busy);
    final scope = currentScope();
    if (scope == null)
      return const CodeScanResult(CodeScanStatus.sessionChanged);
    final generation = ++_generation;
    _busy = true;
    try {
      final raw =
          await (_read?.call() ??
              channel.invokeMethod<Object?>('scanCode128', {
                'storeId': storeId,
              }));
      if (_disposed || generation != _generation || currentScope() != scope)
        return const CodeScanResult(CodeScanStatus.sessionChanged);
      if (raw == null) return const CodeScanResult(CodeScanStatus.cancelled);
      if (raw is! String) return const CodeScanResult(CodeScanStatus.invalid);
      String code;
      try {
        code = labelQrCod(raw);
      } on FormatException {
        return const CodeScanResult(CodeScanStatus.invalid);
      }
      apply(code);
      return CodeScanResult(CodeScanStatus.success, code);
    } on PlatformException catch (error) {
      if (_disposed || generation != _generation || currentScope() != scope)
        return const CodeScanResult(CodeScanStatus.sessionChanged);
      return CodeScanResult(switch (error.code) {
        'SCAN_BUSY' => CodeScanStatus.busy,
        'SCANNER_UNAVAILABLE' => CodeScanStatus.unavailable,
        'PLAY_SERVICES_UNAVAILABLE' => CodeScanStatus.playServices,
        'CAMERA_PERMISSION' => CodeScanStatus.permission,
        'INVALID_CODE' => CodeScanStatus.invalid,
        _ => CodeScanStatus.failed,
      });
    } on MissingPluginException {
      if (_disposed || generation != _generation || currentScope() != scope)
        return const CodeScanResult(CodeScanStatus.sessionChanged);
      return const CodeScanResult(CodeScanStatus.unavailable);
    } catch (_) {
      return const CodeScanResult(CodeScanStatus.failed);
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _disposed = true;
    _generation++;
  }
}
