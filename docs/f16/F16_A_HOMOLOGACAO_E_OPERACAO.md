# F16-A — homologação e operação HML

Estado: homologada em HML; PROD não promovido.

Procedimento corrigido localmente em F16-C.1: transação com `{maxAttempts: 1}`; `node tools/f16a-f15-admission-toggle.test.cjs` valida dez cenários simulados sem Firestore remoto. Uso: `node tools/f16a-f15-admission-toggle.cjs disable` para prévia, `disable --apply` para desativar, `enable --apply` para restabelecer, sempre após autorização/janela segura. A versão corrigida não foi executada remotamente; a alternância HML anterior é evidência distinta. Não usar em PROD.

## Componentes

- Admissão independente: `functions/f15/cash/f15Admission.js`, consumida por `cashDayV1.js`.
- Financeiro Flutter: `cash_check_service.dart`, `cash_management_reader.dart`, `cash_management_pdf.dart`, `manual_cash_screen.dart` e `cash_check_panel.dart`.
- Barra Nova Venda: `new_sale_screen.dart`; o fluxo Web `_waitingSalesCountStream` usa `asBroadcastStream()` para permitir remontagem após fechar a pesquisa.
- Rules: `f15Admission` e `stores/{storeId}/cashChecks/**` bloqueados para acesso direto.

## Contrato e segurança

O documento `f15Admission/{storeId}` exige `schemaVersion=1`, `projectId`, `storeId` e `enabled=true`. O procedimento operacional local `tools/f16a-f15-admission-toggle.cjs` aceita somente HML/Loja Modelo, valida precondições e altera apenas `enabled` em transação. Não altera `storeWriterAdmission` comercial.

## Evidências

Release Web HML BUG-001: `1797576527278000` / `431c9285c6ae80ed`. Conferência HML de 18/12 persistida com expected/count 1200 centavos e diferença zero. Desativação e restabelecimento F15 executados uma vez cada, com hash financeiro preservado. Testes automatizados e homologação manual do proprietário permanecem distinguidos.
