String overdueNotice({required String? dueDate, required DateTime now}) {
  final parsed = DateTime.tryParse(dueDate ?? '');
  if (parsed == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dueDate ?? '') ||
      parsed.toIso8601String().substring(0, 10) != dueDate) {
    return 'Atenção: Sua fatura está em atraso. Consulte a fatura para regularizar.';
  }
  final sp = now.toUtc().subtract(const Duration(hours: 3));
  final days = DateTime.utc(sp.year, sp.month, sp.day)
      .difference(DateTime.utc(parsed.year, parsed.month, parsed.day)).inDays;
  if (days > 4) return 'Sua tolerância foi encerrada. Consulte a fatura para regularizar; o estado do acesso aguarda atualização do servidor.';
  if (days == 4) return 'URGENTE: Sua fatura venceu e seu acesso será bloqueado HOJE.';
  if (days == 3) return 'Atenção: Hoje é o último dia de tolerância. Seu acesso será bloqueado amanhã se o pagamento não for identificado.';
  if (days >= 1) return 'Atenção: Sua fatura venceu. Você tem ${4 - days} dias para pagar antes do bloqueio.';
  return 'Atenção: Sua fatura está em atraso. Consulte a fatura para regularizar.';
}
