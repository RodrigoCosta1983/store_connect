# F12-A.4 - Interface e apresentacao monetaria

Candidata HML: C:\Users\rodri\scbuild\f12a1hml. Validacao local encerrada em 08/12/2026. Versao conjunta HML escolhida pelo proprietario: 1.0.12 (56). Nenhuma promocao PROD autorizada.

- Nova Venda, carrinho simples, total e selecao/carrinho de variantes: BRL pt_BR, duas casas, agrupamento e espaco normal. Valores e calculos intactos.
- Mensagens operacionais especificas, sem excecoes brutas nem falsa certeza de falha da venda. Controles de estoque, preco, sessao e resultado incerto preservados. Formatador de entrada/pagamento dividido, recibos e transacoes preservados. Sem revisao geral de outras telas.
- Referencia funcional: composicao Android PROD55 local; distribuicao Play nao comprovada neste ciclo.
- Analise original: exit 1; zero erros, dois warnings preexistentes de selecao de cliente no carrinho (unused_field _selectedCustomer e unused_element _selectCustomer) e 37 infos. Codigo de selecao de cliente preservado. Sem desativar regras do analyzer.
- Cinco regressoes aprovadas no primeiro runner; a nova suite nao carregou por bloqueio de integridade Windows, eventos 3077 e 3033 informados pelo proprietario. Chrome apresentou timeout de carregamento. Os seis novos testes passaram em execucao nativa isolada, exit 0, segundo a saida PowerShell fornecida pelo proprietario. A protecao Windows havia sido desativada temporariamente pelo proprietario; recomendada reativacao. Nenhuma politica e alterada pelo executor.
- 64 aprovacoes acumuladas (34+18+6+6), mais regressoes direcionadas reexecutadas; nao constitui uma nova execucao de 64 casos nem homologacao fisica da composicao conjunta. Os testes foram preservados e conferidos por hash, sem reexecucao neste fechamento.
- Latencia da primeira venda em observacao. F12-B/C e observabilidade nao iniciadas. Sem recuperacao/reenvio de vendas. Nenhuma alteracao de PROD, dispositivos, infraestrutura ou Git.

Manifest de fontes para build HML: C:\Users\rodri\scbuild\f12a4-validacao-20261208-112224-ec514314-fechamento-hml56\SOURCE_MANIFEST_NEXT_HML_BUILD.json.
Evidencias: C:\Users\rodri\scbuild\f12a4-validacao-20261208-112224-ec514314-fechamento-hml56. Resultado manual transcrito, nao capturado automaticamente pelo executor.
## Complemento — cadastro de variantes — 09/12/2026

Candidata HML mantida em C:/Users/rodri/scbuild/f12a1hml. Corrigida somente a apresentacao do erro no cadastro: mapeador de mensagens revisadas no padrao existente, sem excecao bruta/stack trace. variant-sales-not-admitted informa falta de habilitacao da loja; contexto alterado, pendencias, resultados incertos e recusas permanecem especificos. Servicos/transacoes/persistencia/admissoes intactos.

12 novos testes direcionados aprovados (exit0), por simulacao de excecoes/estados; analise dos tres arquivos: zero erros/warnings, 22 infos existentes. As 64 aprovacoes anteriores e seus testes foram preservados, sem repeticao. Nenhum build, instalacao, publicacao ou teste comercial. APK56 preservado com SHA256 d019c6aa429845ce31569ee3572ac2ae105bf516c002d30a33bb153dcacde645; a correcao ainda nao esta nesse APK.

Leitura HML: ambas as lojas android-f10-aminah-hml e android-f10-farma-hml possuem Business active, admin ativo, catalog1/variantSales2/unified3/android4 e writer legacy1. Entretanto, seus unicos usuarios sao tecnicos .invalid, emailVerified false, bloqueados pelo login normal. Nenhuma pronta para homologacao manual sem alteracao adicional. Proposta nominal para a Loja Modelo apenas documentada, aguardando autorizacao especifica; nenhum gate/admissao/usuario/Rules alterado.

Manifest vigente para futura compilacao autorizada: C:\Users\rodri\Documents\ChatGPT\Store&Connect\f12a4-variantes-20261209\SOURCE_MANIFEST_NEXT_HML_BUILD.json. Relatorio: C:\Users\rodri\Documents\ChatGPT\Store&Connect\STORECONNECT_F12_A4_VARIANTES_HML_20261209.txt. Manifest anterior preservado como historico. Latencia da primeira venda em observacao; F12-B/C e observabilidade nao iniciadas. Indice Git e operacoes protegidas preservados.
