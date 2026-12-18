# Histórico de problemas e soluções

## F16-C.1 — limite de tentativas do procedimento administrativo

A consolidação F16-B condensou o procedimento executado em HML: declarações agrupadas, nomes before/first e expected/next, mensagem conjunta de ambiente e retorno de leitura condensado. As condições e transições são equivalentes; a diferença textual não comprova regressão funcional. Ambos omitiram a opção de tentativas na transação. Correção mínima no arquivo Git: `{maxAttempts: 1}`, suportado pelos tipos do SDK instalado. Referência HML SHA-256: 29AC142F9DE22B819107DB3E8D452AD13547AFE5981F65B922268660646E3FC9; Git original: A7F2E8B23A30ED503708436BC15A9FFF70F0F6A1160F0996AC3F2CE92AB31482. Dez cenários locais com SDK simulado aprovados: habilitar, desabilitar, recusar projeto/loja/estado/schema/documento de projeto incorretos, conflito concorrente, ABORTED e prévia sem escrita. Opção de uma tentativa verificada e campo extra preservado. Nenhuma conexão remota. Prevenção: preservar o procedimento executado na consolidação e revisar explicitamente opções de retry. Commit identificável pelo título `fix(f16c1): limit F15 administrative transaction to one attempt`.

## F16-A — encerramento documental da homologação integrada — 18/12/2026

## F16-A — comprovação técnica da conferência — 18/12/2026

## F16-A — procedimento de quota e Rules HML confirmado — 18/12/2026

## F16-A — procedimento administrativo F15 concluído — 18/12/2026

Procedimento local `tools/f16a-f15-admission-toggle.cjs`, restrito a HML e à Loja Modelo `F1ediJCWm8kmUKy3vTK1`, validou schema/projeto/loja/estado e alterou somente `enabled` em transação com precondição. Sequência única: `true -> false`, verificação somente leitura do contrato e preservação de `cashChecks/day:2026-12-18`, depois `false -> true` e verificação final. O `storeWriterAdmission` comercial permaneceu legacy/epoch 1. A conferência, vendas, estoque e dados financeiros ficaram inalterados. A evidência integrada anterior 403/200 de `getCashDayStateV1` foi reaproveitada. Resultado: procedimento, desativação, restabelecimento, preservação, isolamento e compatibilidade por evidências reaproveitadas aprovados em HML; PROD não promovido.

Reutilizado o procedimento documentado com `x-goog-user-project: store-connect-hml`; a release Firestore HML aponta para o ruleset `4581496f-bfed-4249-b188-b559caeb15ca`. O ruleset publicado bloqueia diretamente `f15Admission` e `cashChecks` e exclui `cashChecks` do match genérico. A leitura de `f15Admission/F1ediJCWm8kmUKy3vTK1` confirmou `enabled=true`, projeto e loja HML corretos. O script canônico encontrado (`scripts/f9-commercial-hml-admission.cjs`) opera `storeWriterAdmission` comercial e não fornece transição F15. Nenhuma escrita foi feita; desativação/restabelecimento F15 permanece pendente até existir mecanismo canônico explícito.

Leitura Firestore HML confirmou o documento do dia `stores/F1ediJCWm8kmUKy3vTK1/cashChecks/day:2026-12-18` e seu único `lastCheckId` de reconciliação. O registro persistido tem expected/count 1200 centavos, diferença zero, total de vendas 4600, dinheiro 1200, débito 3400, status confirmed e timestamp `2026-12-18T06:00:30.859Z`; os dados correspondem ao histórico/PDF manualmente aprovados. O controle `storeWriterAdmission` consultado permanece legacy/epoch 1 e não foi confundido com admissão F15. Rules não puderam ser reconfirmadas por API devido a HTTP 403. Nenhuma alternância ou escrita foi executada. Isolamento integrado, proteção direta e alternância F15 independente continuam pendentes.

Homologações manuais e testes anteriores foram reaproveitados sem repetição. A conferência de 18/12 foi informada pelo proprietário com R$46,00 em vendas, R$12,00 em dinheiro, R$34,00 em débito, saldo esperado/contado de R$12,00, diferença zero e PDF em `2026-12-18T06:00:30.859Z`; persistência e unicidade técnica não puderam ser confirmadas nos registros disponíveis. A negativa F15 HTTP 403 `f15-store-not-admitted` antes da admissão e HTTP 200 depois permanece evidência válida. Isolamento, proteção direta, desativação/restabelecimento e compatibilidade integral permanecem pendentes por ausência de comprovação autoritativa e por restrições de Rules/operador. Resultado: `HOMOLOGACAO_F16A=PENDENTE`, `PRONTO_PARA_PREPARACAO_PILOTO_PROD=NAO`.

## F16-A — conferência manual informada pelo proprietário — 18/12/2026

O proprietário informou aprovação manual da conferência HML de 18/12/2026 (R$12,00 em dinheiro, R$34,00 em débito, saldo esperado e contado de R$12,00, diferença zero), com confirmação do servidor, histórico e PDF conferidos; horário do PDF `2026-12-18T06:00:30.859Z`. O registro técnico persistido e a unicidade lógica não foram consultados/confirmados neste ciclo. “Nome indisponível” no PDF permanece pendência independente. A negativa F15 HTTP 403 `f15-store-not-admitted` com Auth/App Check válidos é evidência anterior reaproveitada. Isolamento, acesso direto, desativação individual/restabelecimento e compatibilidade integral permanecem pendentes.

Índice central pesquisável de problemas corrigidos. Preserve os registros anteriores e vincule os relatórios existentes quando contiverem detalhes. Atualize cada entrada após homologação, versionamento ou publicação. Separe hipóteses de causas comprovadas.

## Modelo de registro

- Data da ocorrência
- Problema, ambiente e versão afetados
- Sintomas e procedimento de reprodução
- Causa técnica comprovada e hipóteses ainda não confirmadas
- Solução aplicada e explicação técnica
- Arquivos, classes e métodos modificados
- Testes realizados e resultados
- Situação de homologação e publicação
- Commit e branch, quando disponíveis
- Cuidados para evitar recorrência e referências aos registros anteriores

## Correções anteriores

Os registros históricos em CURRENT_WORK.md e na documentação específica permanecem fontes de evidência. Inclua aqui cada nova correção com links para esses registros, sem reclassificar eventos anteriores sem comprovação.
## BUG-001 — Barra de Nova Venda após fechar pesquisa — 18/12/2026

- Ambiente e versão: Web HML, release 1797576527278000, versão 431c9285c6ae80ed. Proprietário também reproduziu em PROD.
- Sintomas e reprodução: abrir pesquisa, buscar COD e fechar pelo X. Lupa e carrinho desaparecem, hambúrguer e Home deixam de responder. Console registrou Bad state: Stream has already been listened to.
- Causa comprovada: na Web, NewSaleScreen.initState cria Stream.value(0), de assinatura única, para _waitingSalesCountStream. O StreamBuilder do indicador é removido ao abrir a pesquisa e volta a assinar o mesmo fluxo quando ela fecha. A exceção foi reproduzida em teste; o proprietário confirmou a mesma exceção na sessão afetada.
- Solução local: somente o fluxo constante Web passa a aceitar novas assinaturas por asBroadcastStream. O indicador continua condicionado ao estado de pesquisa. A alteração anterior de Visibility foi removida. Nenhum outro fluxo foi convertido. A fixture do repositório observável foi ajustada para permitir múltiplos ouvintes, sem alterar asserções.
- Arquivos: lib/screens/sales/new_sale_screen.dart, classe _NewSaleScreenState, initState; test/f16a_barra_regressao_test.dart, fixture _Offline.
- Validação: teste Flutter local direcionado passou para busca por COD, retorno dos ícones e preservação de item no carrinho. A tentativa do mesmo teste no Chrome permaneceu carregando e foi interrompida, sem resultado. Busca por nome, navegação hambúrguer e Home, indicador e console na versão corrigida ainda não foram validados em Chrome.
- Situação: CORRIGIDO E HOMOLOGADO EM HML por validação manual do proprietário em 18/12/2026. A release 1797576527278000 (versão 431c9285c6ae80ed) está LIVE; SHA-256 público de main.dart.js: B1B65E0A8FEC473B86E5B8677B0D3110635B373A9117A23CFEADAE426F60C9D0. Testes automatizados anteriores permanecem distintos da homologação manual. PROD aguarda promoção autorizada.
- Homologação manual aprovada: pesquisa por nome, COD simples e COD de variante; retorno da lupa e do carrinho; preservação dos itens no carrinho; funcionamento do hambúrguer e Home; indicador de conexão; ausência da exceção no console.
- Prevenção: não reassinar um Stream de assinatura única após remontagem. Preservar os fluxos reais e verificar tanto o ciclo de vida quanto a capacidade de múltiplos ouvintes das fixtures.
### BUG-001 — publicação Web HML

Publicada em 18/12/2026 exclusivamente no Hosting store-connect-hml. Release 1797576527278000, versão 431c9285c6ae80ed. SHA-256 público main.dart.js B1B65E0A8FEC473B86E5B8677B0D3110635B373A9117A23CFEADAE426F60C9D0, igual ao artefato compilado. Rotas e cabeçalhos existentes confirmados. Situação atual: CORRIGIDO E HOMOLOGADO EM HML após aprovação manual do proprietário; a anotação anterior de AGUARDANDO HOMOLOGAÇÃO MANUAL fica superada por esta evidência.
