import 'package:flutter/material.dart';
import '../services/native_sale_finalization.dart';

extension NativeSaleOutcomePresentation on NativeSaleOutcome {
  bool get confirmed => this == NativeSaleOutcome.confirmed ||
      this == NativeSaleOutcome.confirmedCachePending;
  String get message => switch (this) {
    NativeSaleOutcome.sending => 'Confirmando esta venda no servidor…',
    NativeSaleOutcome.confirmed => 'Venda confirmada no servidor.',
    NativeSaleOutcome.confirmedCachePending =>
      'Venda confirmada no servidor. Atualização do estoque local pendente.',
    NativeSaleOutcome.offlinePending =>
      'Venda salva no dispositivo — aguardando sincronização.',
    NativeSaleOutcome.unknown =>
      'Resultado desconhecido. Intenção original preservada; não repita a venda.',
    NativeSaleOutcome.rejected =>
      'Venda não realizada. Intenção original preservada para revisão.',
    NativeSaleOutcome.authOrPermission =>
      'Não foi possível validar autenticação, App Check ou permissão. '
      'Intenção preservada; não repita a venda.',
  };
}

/// No submit/retry/receipt/fiscal callback exists in this presentation widget.
class NativeSaleCompletion extends StatelessWidget {
  final NativeSaleOutcome outcome;
  final VoidCallback onClose;
  const NativeSaleCompletion({super.key, required this.outcome, required this.onClose});
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: SafeArea(child: SingleChildScrollView(child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (outcome == NativeSaleOutcome.sending) const CircularProgressIndicator()
        else Icon(outcome.confirmed ? Icons.check_circle : Icons.info_outline,
          color: outcome.confirmed ? Colors.green : Colors.orange),
        const SizedBox(height: 16),
        Semantics(liveRegion: true, child: Text(outcome.message, textAlign: TextAlign.center)),
        const SizedBox(height: 16),
        FilledButton(onPressed: outcome == NativeSaleOutcome.sending ? null : onClose,
          child: Text(outcome.confirmed ? 'Finalizar' : 'Entendi — preservar pendência')),
      ]),
    ))),
  );
}
