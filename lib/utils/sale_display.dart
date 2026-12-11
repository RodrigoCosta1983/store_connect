import 'package:intl/intl.dart';

// Presentation only. Never use this output to calculate or persist a sale.
final _saleMoneyFormat = NumberFormat.currency(
  locale: 'pt_BR', symbol: r'R$', decimalDigits: 2,
);

String saleDisplayMoney(num value) => _saleMoneyFormat.format(value)
    .replaceAll('\u00a0', ' ').replaceAll('\u202f', ' ');

// Only explicitly reviewed business messages are exposed. No raw exception,
// arbitrary server message, identifiers, or technical details reach the panel.
String saleDisplayError(Object error, {required String fallback}) {
  if (error is StateError) {
    switch (error.message) {
      case 'Estoque insuficiente para esta variante.':
        return 'Estoque insuficiente para esta variante.';
      case 'Preço alterado. Remova a linha e selecione a variante novamente.':
        return 'Preço alterado. Remova a linha e selecione a variante novamente.';
      case 'Contexto ou admissão alterado. Revise o carrinho.':
        return 'O contexto da venda mudou. Revise o carrinho.';
      case 'Operador ou loja alterado. Venda preservada na origem.':
      case 'Pendência inválida ou de outro operador. Retome na sessão original.':
        return 'A loja ou a sessão mudou. Retome a venda na sessão original.';
      case 'Não foi possível consultar o servidor. Verifique a conexão ou a disponibilidade do serviço. Nenhuma intenção offline criada.':
        return 'Não foi possível consultar o servidor. Verifique a conexão ou a disponibilidade do serviço. Nenhuma venda offline foi preparada.';
      case 'A venda de variantes não está disponível para esta loja ou produto. A recusa do servidor não indica falta de conexão.':
        return 'A venda de variantes não está disponível para esta loja ou produto. A recusa do servidor não indica falta de conexão.';
      case 'A sessão ou a permissão para consultar variantes não foi aceita. Verifique o acesso à loja.':
        return 'A sessão ou a permissão para consultar variantes não foi aceita. Verifique o acesso à loja.';
      case 'O servidor não confirmou as variantes. Nenhuma intenção offline criada.':
        return 'O servidor não confirmou as variantes. Nenhuma venda offline foi preparada.';
      case 'Disponibilidade não confirmada pelo servidor.':
        return 'Disponibilidade não confirmada pelo servidor.';
      case 'Variante indisponível.':
        return 'Variante indisponível.';
    }
  }
  return fallback;
}
