enum HmlProbeState {
  ready,
  busy,
  success,
  authenticationRequired,
  appCheckRejected,
  authenticationOrAppCheckRejected,
  unavailable,
  invalidContext,
  incompatibleReply,
}

class HmlProbeFailure implements Exception {
  final String code;
  final String? stage;
  const HmlProbeFailure(this.code, {this.stage});
}

/// One explicit attempt per controller. No retry, identity or durable intent.
class HmlProbeController {
  final bool Function() authenticated;
  final Future<Map<String, dynamic>> Function() invoke;
  HmlProbeState state = HmlProbeState.ready;
  bool attempted = false;
  DateTime? startedAt, finishedAt;
  HmlProbeController({required this.authenticated, required this.invoke});
  Future<void> run() async {
    if (attempted) return;
    attempted = true;
    if (!authenticated()) {
      state = HmlProbeState.authenticationRequired;
      return;
    }
    state = HmlProbeState.busy;
    startedAt = DateTime.now().toUtc();
    try {
      final reply = await invoke();
      state =
          reply.length == 2 &&
              reply['schemaVersion'] == 1 &&
              reply['status'] == 'ok'
          ? HmlProbeState.success
          : HmlProbeState.incompatibleReply;
    } on HmlProbeFailure catch (e) {
      state = switch (e) {
        HmlProbeFailure(stage: 'app-check') => HmlProbeState.appCheckRejected,
        HmlProbeFailure(stage: 'auth') => HmlProbeState.authenticationRequired,
        HmlProbeFailure(code: 'unauthenticated') =>
          HmlProbeState.authenticationOrAppCheckRejected,
        HmlProbeFailure(
          code: 'unavailable' ||
              'deadline-exceeded' ||
              'not-found' ||
              'unimplemented',
        ) =>
          HmlProbeState.unavailable,
        HmlProbeFailure(code: 'permission-denied' || 'failed-precondition') =>
          HmlProbeState.invalidContext,
        _ => HmlProbeState.unavailable,
      };
    } catch (_) {
      state = HmlProbeState.unavailable;
    } finally {
      finishedAt = DateTime.now().toUtc();
    }
  }
}

String hmlProbeMessage(HmlProbeState state) => switch (state) {
  HmlProbeState.ready => 'Prova técnica pronta. Nenhuma chamada foi realizada.',
  HmlProbeState.busy => 'Verificando App Check…',
  HmlProbeState.success => 'App Check aceito pela Function técnica HML.',
  HmlProbeState.authenticationRequired =>
    'Autenticação necessária. Entre pessoalmente no fluxo HML; esta prova não faz login.',
  HmlProbeState.appCheckRejected =>
    'App Check recusado. Preserve o registro de depuração e confira os logs HML.',
  HmlProbeState.authenticationOrAppCheckRejected =>
    'Autenticação ou App Check recusado. Os logs HML distinguem a causa; não repita automaticamente.',
  HmlProbeState.unavailable =>
    'Prova indisponível. A Function pode não estar publicada ou não estar acessível.',
  HmlProbeState.invalidContext =>
    'Prova bloqueada por contexto ou permissão. Nenhuma operação comercial foi solicitada.',
  HmlProbeState.incompatibleReply =>
    'Resposta técnica não reconhecida. Não considerar a prova aprovada.',
};
