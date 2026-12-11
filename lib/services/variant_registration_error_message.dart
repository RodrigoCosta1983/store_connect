import 'package:cloud_functions/cloud_functions.dart';

// Presentation only, following the reviewed-message policy used by
// saleDisplayError and debtPaymentErrorMessage. Never expose error.toString().
String variantRegistrationErrorMessage(Object error, {String? pendingStatus}) {
  final state = error is StateError ? error.message : null;
  if (state == 'Operador ou loja alterado. Intenção preservada na origem.' ||
      state == 'Identidade inválida.') {
    return 'A loja ou a sessão mudou. Confira o cadastro na sessão original, sem reenviar.';
  }
  if (pendingStatus == 'unknown' ||
      state == 'Resultado desconhecido preservado. Consulta sem reenvio.' ||
      state == 'Resultado desconhecido exige recuperação.' ||
      state == 'Consulta de resultado incompatível.' ||
      state == 'Comprovante inválido. Recuperação necessária.') {
    return 'O resultado do cadastro ainda não foi confirmado. Consulte a operação original, sem reenviar.';
  }
  if (pendingStatus == 'rejected' || state == 'Cadastro rejeitado encerrado.') {
    return 'O cadastro foi recusado. Confira a operação original antes de preparar outro cadastro.';
  }
  if (pendingStatus == 'prepared' ||
      state == 'Recupere o cadastro pendente antes de iniciar outro.' ||
      state == 'Outra tentativa está usando este cadastro.') {
    return 'Há um cadastro pendente. Confira a operação original antes de iniciar outro cadastro.';
  }
  if (error is FirebaseFunctionsException) {
    final details = error.details;
    final reason = details is Map ? details['reason'] : null;
    if (error.code == 'failed-precondition' &&
        (reason == 'variant-sales-not-admitted' ||
         error.message == 'variant-sales-not-admitted')) {
      return 'Esta loja ainda não está habilitada para cadastrar produtos com variantes neste ambiente.';
    }
    switch (error.code) {
      case 'unauthenticated':
        return 'Entre novamente na sua conta para consultar o cadastro de variantes.';
      case 'permission-denied':
        return 'Sua conta não tem permissão para este cadastro de variantes.';
      case 'failed-precondition':
        return 'O cadastro de variantes não foi autorizado nas condições atuais. Confira a situação da operação.';
      case 'already-exists':
        return 'Há um cadastro ou código em conflito. Confira a operação original e os códigos informados.';
      case 'invalid-argument':
        return 'Os dados do cadastro não foram aceitos. Revise os campos informados.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Não foi possível confirmar o cadastro com o servidor. Confira o estado da operação antes de continuar, sem reenviar.';
    }
  }
  if (state == 'Entre novamente para cadastrar variantes.' ||
      state == 'Perfil ou loja não autorizado.') {
    return 'Confira sua sessão e a permissão de acesso à loja para cadastrar variantes.';
  }
  if (state == 'F10 indisponível para novos cadastros nesta loja.' ||
      state == 'Cadastro F10 ainda não habilitado em PROD.' ||
      state == 'F10 Android online ainda não admitido. Nenhuma operação enviada.') {
    return 'Esta loja ainda não está habilitada para cadastrar produtos com variantes neste ambiente.';
  }
  if (state == 'Não foi possível persistir a intenção. Nenhum envio iniciado.') {
    return 'Não foi possível salvar o cadastro com segurança no aparelho. Nenhum envio foi iniciado.';
  }
  if (state == 'Não há intenção persistida.') {
    return 'Nenhum cadastro protegido foi localizado para consulta nesta sessão.';
  }
  if (state == 'Listagem alterada. Atualize a leitura.' ||
      state == 'Listagem incompleta.') {
    return 'A consulta das variantes não está completa. Atualize a leitura antes de continuar.';
  }
  if (error is FormatException) {
    const reviewed = {
      'Informe nome com até 200 caracteres e de 1 a 120 variantes completas por cadastro.',
      'O COD deve ter no máximo 40 caracteres.',
      'Informe um valor com até dois decimais.',
      'Valor fora do limite seguro.',
      'Informe uma URL HTTPS válida para a imagem.',
      'Cadastro de variantes inválido.',
      'A referência da foto não foi retornada.',
      'Foto sem variante no rascunho.',
      'A foto da variante não retornou uma referência.',
      'Cadastro muito grande. Reduza as opções ou divida em produtos distintos.',
    };
    if (reviewed.contains(error.message)) return error.message;
  }
  return 'Não foi possível confirmar o cadastro. Confira o estado da operação antes de continuar.';
}
