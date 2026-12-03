import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;

import '../firebase/app_environment.dart';
import '../hml_probe/hml_probe_client.dart';
import '../hml_probe/hml_probe_controller.dart';
import '../screens/management/category_management_screen.dart';
import '../screens/management/manage_products_screen.dart';

bool hmlCatalogShortcutsEnabled({
  required bool web,
  required bool android,
  required AppEnvironment environment,
  required String? flavor,
  required String? projectId,
  required String? appId,
}) {
  try {
    requireHmlProbeContext(
      web: web,
      android: android,
      environment: environment,
      flavor: flavor,
      projectId: projectId,
      appId: appId,
    );
    return true;
  } on StateError {
    return false;
  }
}

/// Temporary Android HML entry points. Commercial screens keep their own rules.
class HmlCatalogShortcuts extends StatefulWidget {
  final String storeId;
  const HmlCatalogShortcuts({super.key, required this.storeId});

  @override
  State<HmlCatalogShortcuts> createState() => _HmlCatalogShortcutsState();
}

class _HmlCatalogShortcutsState extends State<HmlCatalogShortcuts> {
  HmlProbeController? _probe;

  bool get _enabled {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        AppConfiguration.environment != AppEnvironment.hml ||
        appFlavor != 'hml') {
      return false;
    }
    final app = Firebase.app();
    return hmlCatalogShortcutsEnabled(
      web: kIsWeb,
      android: defaultTargetPlatform == TargetPlatform.android,
      environment: AppConfiguration.environment,
      flavor: appFlavor,
      projectId: app.options.projectId,
      appId: app.options.appId,
    );
  }

  Future<void> _verify() async {
    if (!_enabled || _probe?.attempted == true) return;
    final probe = _probe ??= createHmlProbeController();
    final pending = probe.run();
    setState(() {});
    await pending;
    if (mounted) setState(() {});
  }

  void _open(WidgetBuilder builder) {
    if (!_enabled) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    return HmlCatalogShortcutsPanel(
      probeState: _probe?.state ?? HmlProbeState.ready,
      attempted: _probe?.attempted ?? false,
      startedAtUtc: _probe?.startedAt,
      onVerify: _verify,
      onProducts: () =>
          _open((_) => ManageProductsScreen(storeId: widget.storeId)),
      onCategories: () =>
          _open((_) => CategoryManagementScreen(storeId: widget.storeId)),
    );
  }
}

class HmlCatalogShortcutsPanel extends StatelessWidget {
  final HmlProbeState probeState;
  final bool attempted;
  final DateTime? startedAtUtc;
  final VoidCallback onVerify;
  final VoidCallback onProducts;
  final VoidCallback onCategories;

  const HmlCatalogShortcutsPanel({
    super.key,
    required this.probeState,
    required this.attempted,
    required this.startedAtUtc,
    required this.onVerify,
    required this.onProducts,
    required this.onCategories,
  });

  @override
  Widget build(BuildContext context) {
    final message = probeState == HmlProbeState.appCheckRejected
        ? 'App Check recusado. Confira os registros HML.'
        : hmlProbeMessage(probeState);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Homologação HML',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('hml-check-auth-app-check'),
                onPressed: attempted ? null : onVerify,
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Verificar Auth/App Check HML'),
              ),
              Text(message, key: const ValueKey('hml-probe-result')),
              if (startedAtUtc != null)
                Text('Chamada UTC: ${startedAtUtc!.toUtc().toIso8601String()}'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('hml-manage-products'),
                onPressed: onProducts,
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Gerenciar Produtos'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('hml-manage-categories'),
                onPressed: onCategories,
                icon: const Icon(Icons.category_outlined),
                label: const Text('Gerenciar Categorias'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
