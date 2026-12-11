## Estado vigente F12-A — preparação seletiva — 11/12/2026

PROD56 é a referência funcional homologada pelo proprietário na CONECT_FARMA em10/12. Esta composição isolada tem somente preparação local sobre c21091f, sem commit/push. Raiz Android PROD56; HML e referências anteriores separados por manifests em deploy/f12 e deploy/f11. Nunca promover indiscriminadamente overrides HML/Web. F12_A_ANDROID_FARMA_CANDIDATE=true continua nominal à CONECT_FARMA Android PROD, sem ampliar F10/F11.

Exceção pontual de análise aprovada nesta preparação: analysis_options.yaml mantém flutter_lints e todas as regras, excluindo somente os sete diretórios de snapshots históricos/saída de diagnóstico enumerados no arquivo. lib/, test/ e ferramentas ativas permanecem analisados. SDK3.32.6/Dart3.8.1 e lock oficial00222ef... preservados; guards intactos. Auxiliar original do cupom e suas dependências recuperados por hashes, sem inventar fixtures.

CURRENT_WORK.md registra homologação manual, testes técnicos separados e estado Git real. F12-B é a próxima etapa HML; F12-C espera B; caixa depois de toda a F12. Planejamentos não são autorização de implementação. Primeira venda em observação. Não executar commit/push/publicação sem aprovação específica da preparação. Preserve checkout original, índice, trabalhos independentes e tentativas protegidas.

## Estado vigente F11 — consolidação de 06/12/2026

Branch de consolidação: feat/f11-consolidacao-prod-54. Não fazer merge automático em main/master. O checkout original feat/f11-etiquetagem, seu índice e quatro documentos staged são independentes e devem permanecer intactos.
F11 desenvolvido e homologado em HML. Web PROD LIVE cd8adcfe5530718b/release 1796527627441000; Android1.0.10 (54) validado e enviado MANUALMENTE pelo proprietário à Play, em análise. Não declarar homologação comercial PROD 54, Web consolidada nas duas lojas ou impressão física AMINAH como concluídas.
Referências: deploy/f11/reference-index.json e deploy/f11/RECOVERY.md; documentação de estado/reprodução em docs/releases/f11/RELEASE_1_0_10_54.md; especificação corrente em docs/etiquetagem/F11_ETIQUETAGEM_E_IDENTIFICACAO_DE_PRODUTOS.md. A raiz mantém a composição Android PROD 54; Web PROD e HML exigem seus overlays explícitos. Nunca trocar o helper Android prod_f10_target.dart pelo Web. O Android preserva isF10AndroidCandidate, isF10OnlineStore e requireAndroidF10Admission, SHA-256 30b44aa1f67767fd486d5a71af77c299b3dc7596da69e1cd94ba4e44508819cd.
Flutter 3.32.6/Dart 3.8.1, Java 21.0.12.101, Gradle 8.12 e lock aprovados; compilar Android somente em caminho sem espaços/caracteres especiais. Assinatura privada fica no Windows. Não versionar APK/AAB/keystore/key.properties/ADC/bancos/backups privados. Verificador local scripts/f11/verify_references.py não compila, publica ou usa credenciais.
Disponibilidade F11 PROD apenas para MKbZSI6ncHYZAEmFvCv9 e yeq1EoG6PNUseAEojwa8; HML preservado. Resolvedor autoritativo anterior continua não publicado/inativo e preservado no checkout original. Pesquisa/câmera apenas preenchem/filtram; seleção é manual. Não alterar writers, gates, admissões ou dados comerciais por causa de etiquetas/leitura.
Esta seção atualiza o estado do F11; notas F10/F7 e relatórios anteriores abaixo são históricos. Regras de segurança e preservação continuam válidas.

## Consolidacao GitHub F10 - 03/12/2026

Branch vigente: feat/f10-android-1.0.9-53 (as notas F7 abaixo sao historicas). Os fontes exatos das dez Functions F10 publicadas Web/Android ficam em deploy/f10/prod/functions, com manifests e configuracoes; HML aprovado fica separado em deploy/f10/hml/functions. Isso preserva o functions/ principal e seus outros modulos/trabalhos locais, sem sobrescrever seu index global. Nunca usar uma composicao antiga/geral para restaurar cegamente as dez Functions seletivas.
Recuperacao: deploy/f10/RECOVERY.txt e scripts/f10/verify_published_sources.py. Preservar AAB/keystore/credenciais e .local-preservation privados fora do GitHub. Nenhuma limpeza e autorizada por esta consolidacao; trabalhos independentes staged/unstaged precisam de tratamento proprio.
O relatorio final com SHA do commit e confirmacao do push e gerado apos o push em STORECONNECT_CONSOLIDACAO_GITHUB_F10_20261203.txt local; o escopo reprodutivel e versionado em docs/releases/f10/CONSOLIDACAO_20261203.txt.

## F10 Android AMINAH habilitado e CONECT_FARMA homologada — 03/12/2026

CONECT_FARMA: homologacao comercial Android1.0.9 (53) APROVADA pelo proprietario no Motorola One Fusion, nos16 itens declarados, incluindo vendas simples/variantes/mistas, pagamentos, fiado, estoque, financeiro, relatorios e impressao. Nao foram testes executados pelo agente; nao repetir os ja aprovados.
AMINAH yeq1EoG6PNUseAEojwa8: Android online enabled/epoch4, transicao unica pelo contrato existente em 03/12/2026 10:21:57 America/Sao_Paulo. Catalog1/VariantSales2/UnifiedWeb3/Writer1 preservados.
Android CONECT_FARMA e contratos Web das duas lojas preservados. Dez Functions existentes e bindings inalterados; nenhuma republicacao. Gates piloto e independente continuam disabled. Sem alteracoes Rules/IAM/Hosting/Flutter, novo APK/AAB, vendas AMINAH, acesso a aparelhos ou operacoes protegidas.
Relatorio: docs/releases/F10_ANDROID_AMINAH_E_HOMOLOGACAO_CONECT_FARMA_20261203.txt. Este registro atualiza as notas historicas de AMINAH Android pendente/nao habilitado e CONECT_FARMA aguardando homologacao.
Melhorias futuras registradas somente para HML: abertura da gestao; selecao de variantes; abertura do pagamento/confirmacao; erros amigaveis sem stack trace; apresentacao monetaria. Nao implementar nesta etapa. Lista: docs/backlog/F10_ANDROID_MELHORIAS_HML_20261203.txt.
Preservar todas as decisoes, configuracoes e registros anteriores, dados locais e as duas tentativas protegidas do Samsung. Execucao desta habilitacao encerrada.

## F10 Android PROD CONECT_FARMA habilitado — 03/12/2026

Ciclo expressamente autorizado concluido em 03/12/2026 08:24:49 America/Sao_Paulo: dez Functions F10 publicadas ACTIVE em store-connect-app/us-central1 com o pacote SHA-256 68bef5365622b7f0fd35443b1d279fa82d4fce3118093f000558b58417cf7688.
CONECT_FARMA MKbZSI6ncHYZAEmFvCv9: Android online enabled, epoch4, parent Web unified3/writer1. Catalog1/variantSales2/unifiedWeb3/writer1 preservados.
AMINAH yeq1EoG6PNUseAEojwa8: Web preservada, Android NAO habilitado (androidOnline ausente). Nao ativar Android AMINAH sem nova autorizacao nominal.
Gates Android enabled vinculados ao pacote aprovado; gates F10_PILOT_WRITES e F10_INDEPENDENT_WRITES continuam disabled. Rules/IAM/Hosting/Flutter/dados comerciais e operacoes protegidas inalterados.
Transicao administrativa executada uma vez pelo contrato homologado, com audit real. Sem retry/replay/rollback, venda de teste ou acesso a aparelhos. Nenhum novo APK/AAB.
Evidencias e revisoes: docs/releases/F10_ANDROID_PROD_CONECT_FARMA_20261203.txt. Homologacao manual no Motorola fica para o proprietario; nao declarar testes funcionais ainda nao realizados.
Este registro atualiza as notas anteriores de backend/admissao Android PROD pendentes. Preservar todas as demais decisoes e os registros historicos abaixo.

## AAB oficial 1.0.9 (53) validado no Windows — 03/12/2026

Compilacao MANUAL do proprietario no projeto original: BUILD SUCCESSFUL in5m36s,507 tarefas(435 executadas/72 atualizadas), finalizada01:14:31 em America/Sao_Paulo. Logs existentes confirmados; nenhum novo build pelo agente.
O proprietario informou Smart App Control temporariamente desativado por iniciativa propria, com Microsoft Defender ativo. Este registro atualiza o estado historico descrito abaixo; nao autoriza agentes a alterar politicas ou controles de seguranca.
AAB validado: releases/android/1.0.9+53/storeconnect-prod-1.0.9+53.aab
SHA-256: f386f009b13ad3f840218cf783a85481ee88bfef9b980e05d4ef07d5b47f8d01
VersionName1.0.9, versionCode53, com.storeeconnect.app, FirebasePROD, assinatura oficial de upload, ABIs Flutter ARMv7/ARM64/x86_64, bundle e ELF64 alinhados16 KB; define F10_ANDROID_ONLINE_CANDIDATE=true confirmado no comando real da compilacao.200 arquivos Dart e lock preservados em relacao a ef59c654.
Relatorio: docs/releases/F10_AAB_1_0_9_53_VALIDADO_20261203.txt. Pronto para envio MANUAL do proprietario; nenhuma publicacao Play, instalacao ou alteracao de backend/admissoes PROD foi feita. Nao reconstruir o bundle validado sem necessidade e autorizacao.
Mantida a decisao Windows/projeto original; nenhuma instalacao Linux/Ubuntu/WSL adicional/Docker/VM. Preservar configuracoes, dados locais, tentativas protegidas e dispositivos.

## Decisao vigente — manter o ambiente Windows original (02/12/2026)

Determinacao expressa do proprietario: manter C:\Users\rodri\Projetos\store_connect e o Windows restaurado, com Flutter 3.32.6 / Dart 3.8.1.
Nao instalar Linux, Ubuntu, WSL adicional, Docker ou maquinas virtuais. Esta decisao substitui as instrucoes anteriores de retomada desses ambientes; nao executar os antigos roteiros de instalacao.
O caminho escolhido para o bloqueio conhecido do Smart App Control e solicitar revisao dos executaveis oficiais Flutter no portal Microsoft Security Intelligence: https://www.microsoft.com/en-us/wdsi/filesubmission, produto Smart App Control.
Reutilizar hashes, CodeIntegrity e procedencia ja coletados. Preparar somente os executaveis oficiais exatos e evidencias sanitizadas; nao enviar codigo Store&Connect, credenciais, chaves, configuracoes privadas ou dados comerciais. O envio inicial e manual; nao foi efetuado pelo agente.
Nao repetir diagnosticos, fazer novos builds, atualizar SDK/dependencias ou desativar/enfraquecer controles de seguranca como parte dessa solicitacao. A revisao nao garante desbloqueio; aguardar resposta antes de nova decisao.
Objetivo mantido: gerar APKs e AABs normalmente no Windows usando o projeto original e as configuracoes aprovadas. Preservar todos os dados locais, operacoes historicas/protegidas e dispositivos.

## Ambiente oficial Store&Connect — configuracao fixada em 02/12/2026

Referencia: checkpoint ef59c654; projeto C:\Users\rodri\Projetos\store_connect.
Usar exclusivamente Flutter 3.32.6 / Dart 3.8.1 em C:\Users\rodri\develop\flutter_3.32.6.
O Flutter 3.47.5 em C:\Users\rodri\develop\flutter pertence aos demais projetos: nao remover, atualizar, reconfigurar ou alterar o PATH global para esta tarefa.
Abrir StoreConnect-Terminal.cmd para o PowerShell do projeto, ou dot-source tools/Enter-StoreConnect.ps1 no terminal deste projeto. O ambiente e restrito ao processo; flutter/dart passam pelo guard de SDK/lock e usam caminhos absolutos.
Para iniciar a IDE com o mesmo PATH, usar StoreConnect-AndroidStudio.cmd. Uma instancia da IDE ja aberta conserva seu ambiente anterior: fechar/reabrir normalmente antes de utilizar esse launcher; nao encerrar automaticamente trabalho do usuario. Na IDE, manter o Dart SDK em flutter_3.32.6/bin/cache/dart-sdk e Gradle JDK 21; nao aceitar migracoes automaticas.
pubspec.lock e analysis_options.yaml oficiais sao os de ef59c654. Nunca usar flutter upgrade, channel, downgrade, pub upgrade/add/remove ou resolver dependencias pelo SDK 3.47.5 neste projeto.
Metadados: quando realmente necessario, usar o Flutter fixado com pub get --offline --enforce-lockfile (sem upgrade). Nao editar arquivos gerados manualmente para simular versoes.
Os comandos de analyze/build/run/test no terminal fixado usam --no-pub. O guard Gradle existente tambem interrompe SDK ou lock divergente. Nao remover os guards para contornar incompatibilidade.
Configuracao AAB preservada: prod; lib/main_prod.dart; F10_ANDROID_ONLINE_CANDIDATE=true; 1.0.9+53; applicationId com.storeeconnect.app; Firebase store-connect-app; assinatura oficial relativa; Gradle 8.12 / JDK 21 / SDK-NDK originais.
As protecoes detectam deriva e impedem execucao pelos caminhos oficiais; nao bloqueiam uma edicao manual deliberada ou um executavel externo chamado por caminho absoluto. Nenhuma politica Windows ou SDK global deve ser alterado.
Smart App Control continua ativo: restaurar configuracao nao remove o bloqueio AOT ja comprovado. Nao tentar build, instalar Linux ou repetir diagnostico sem instrucao especifica.
Preservar os 200 arquivos Dart aprovados, dados locais, operacoes protegidas e dispositivos. Warnings/infos e copias antigas de diagnostico ficam intactos.

# REGRA PRINCIPAL — PROD É A BASE, HML É O DESENVOLVIMENTO

Esta é uma determinação expressa do proprietário do Store&Connect e tem prioridade sobre orientações anteriores conflitantes.

**PROD é a referência funcional oficial do Store&Connect. HML deve reproduzir seu funcionamento, utilizando recursos próprios de homologação.**

Regras obrigatórias:

1. Antes de qualquer investigação ou correção em HML, verificar como a funcionalidade já funciona na versão realmente publicada em PROD.
2. Sempre priorizar a reprodução do código, contratos e comportamento funcional de PROD em HML.
3. Não reinventar funcionalidades que já funcionam em PROD. Não criar mecanismos experimentais, arquiteturas paralelas ou auditorias extensas sem primeiro comparar PROD e HML.
4. HML é o mesmo Store&Connect, com Firebase próprio, Asaas Sandbox, credenciais, dados e configurações isolados.
5. Resolver somente diferenças técnicas reais de ambiente, incluindo assinatura Android, distribuição e Play Integrity, sem enfraquecer a segurança.
6. Desenvolver, corrigir e testar novas funcionalidades em HML antes de promover qualquer alteração a PROD.
7. Nunca alterar PROD sem autorização explícita do proprietário.
8. Preservar dados locais, filas offline e operações comerciais pendentes. As duas tentativas protegidas no Samsung não podem ser modificadas, recuperadas, reenviadas ou excluídas sem autorização específica.
9. Se algo funciona em PROD e falha em HML, comparar primeiro as implementações e corrigir a diferença mínima necessária.
10. Evitar desvios de escopo. Priorizar entregas funcionais, evolução do produto e homologação das lojas.

**ANTES DE PROPOR QUALQUER MUDANÇA, VERIFICAR:**

- Isso já funciona em PROD?
- Podemos reproduzir a solução de PROD em HML?
- Existe uma diferença técnica comprovada entre os ambientes?
- Estamos mantendo o foco nas entregas do Store&Connect?

**PRINCÍPIO INEGOCIÁVEL: NÃO CRIAR UM HML DIFERENTE DO PROD.**

Qualquer exceção depende de justificativa técnica concreta e aprovação expressa do proprietário.

# Store&Connect — Regras para agentes

Este repositório usa desenvolvimento incremental e defensivo.

Antes de trabalhar, leia:

1. este `AGENTS.md`;
2. `docs/codex/CURRENT_WORK.md`;
3. a documentação específica da funcionalidade em `docs/`;
4. o código atual antes de propor alteração.

## Regra principal

Não faça refatorações amplas nem alterações fora do escopo da etapa atual.

O fluxo padrão é:

auditar -> alterar minimamente -> validar -> testar -> revisar diff ->
checkpoint Git -> continuar.

Se o contrato atual já definir claramente a próxima ação, prossiga sem
interromper Rodrigo.

Pare e peça decisão somente quando houver ambiguidade real, mudança
arquitetural, risco, produção ou alteração fora do combinado.

**POLÍTICA DE BRANCHES — DESENVOLVIMENTO POR ETAPAS**

O proprietário definiu que o Store&Connect deve utilizar um modelo simples de desenvolvimento Git, organizado por etapas do projeto.

1. Manter uma branch ativa por etapa de desenvolvimento.
2. Continuar trabalhando nessa branch até a conclusão e homologação da etapa, com commits de checkpoints.
3. Criar uma nova branch apenas no início de outra etapa ou quando houver justificativa técnica concreta.
4. Não criar automaticamente várias branches de review, release, preservação ou worktrees para uma única entrega.
5. Preservar a main e todas as branches existentes até decisão expressa do proprietário.
6. Não realizar merge, exclusão, force-push ou mudança de branch sem autorização.
7. Priorizar a simplicidade, a rastreabilidade e a continuidade do trabalho.
8. Manter a regra fundamental: PROD é a referência funcional; HML é o ambiente de desenvolvimento e homologação.

## Git

Branch atual de desenvolvimento F7:

`feat/f7-intelligent-catalog`

Sempre antes de alterar:

- conferir `git branch --show-current`;
- conferir `git status --short`;
- conferir o HEAD;
- abortar se existirem alterações inesperadas.

Nunca descarte trabalho existente do usuário.

Use:

`git --no-pager diff`

em vez de comandos que abram pager.

Depois de uma alteração:

- executar validações adequadas;
- executar `git diff --check`;
- conferir `git status`;
- fazer commit somente se tudo estiver correto.

Commit e push para a branch atual são permitidos quando:

- a etapa está dentro do contrato já aprovado;
- todos os testes relevantes passam;
- o diff contém apenas o escopo esperado.

Não faça amend de commits anteriores sem solicitação explícita.

## Deploy e produção

NUNCA execute automaticamente:

- `firebase deploy`;
- deploy de Cloud Functions;
- deploy de Hosting;
- publicação Play Store;
- alterações manuais em produção;
- exclusão ou migração de dados reais;
- operações destrutivas em Firestore;
- alterações de cobrança/Asaas em produção.

Essas ações exigem autorização explícita de Rodrigo imediatamente antes
da execução.

Não transforme uma autorização antiga em autorização permanente.

## Firebase / Firestore

Prefira Firestore Emulator para testes.

Nunca use produção como ambiente de teste.

Não exponha:

- tokens públicos completos;
- secrets;
- chaves;
- credenciais;
- dados sensíveis.

Quando um teste necessitar
`CATALOG_TOKEN_ENCRYPTION_KEY`, use uma chave aleatória temporária de
32 bytes no processo, nunca a imprima e restaure o ambiente ao final.

## Catálogo inteligente F7

Documento principal:

`docs/catalog/F7_CATALOGO_INTELIGENTE.md`

O navegador público nunca é autoridade sobre:

- `storeId`;
- `catalogId`;
- preço;
- estoque;
- subtotal;
- total;
- estado do produto.

O servidor deve revalidar o estado atual.

`productId` pode ser enviado pelo cliente público, mas deve ser validado
no servidor.

Uma seleção pública NÃO significa automaticamente:

- venda;
- reserva de estoque;
- decremento de estoque.

Não reutilize a coleção/fluxo `sales` para solicitações públicas sem um
contrato explícito que determine isso.

## Testes do catálogo

Suíte oficial:

executar a partir de `functions`:

`npm run test:catalog`

O runner descobre automaticamente arquivos:

`functions/tests/catalog/*.test.js`

Para o Firestore Emulator atual, usar JDK 21.

JDK confirmado nesta máquina:

`C:\Program Files\Eclipse Adoptium\jdk-21.0.6.7-hotspot`

Se o terminal estiver usando Java antigo, ajuste apenas o ambiente da
sessão quando possível.

Não altere permanentemente o Java do Windows sem necessidade.

## Windows PowerShell

O ambiente usado pelo projeto pode ser Windows PowerShell 5.1.

Evite sintaxe exclusiva do PowerShell 7, incluindo:

- operador `??`;
- operador ternário `? :`.

Evite iniciar uma nova linha com chamada de membro:

Errado:

`$value`
`.Replace(...)`

Correto:

`$value = $value.Replace(...)`

Para cálculos de datas, prefira:

`$span = $today.Date.Subtract($dueDate.Date)`

em vez de quebrar acesso a `.TotalDays` de forma incompatível.

Para JavaScript complexo em testes, não use `node -e` quando houver
risco de aspas serem reinterpretadas pelo PowerShell 5.1.

Prefira criar um `.js` temporário UTF-8 sem BOM e executá-lo com Node.

## Alterações de arquivos

Para patches pequenos:

- faça a menor alteração possível;
- preserve estilo e formatação existentes;
- não rode formatadores no arquivo inteiro se isso produzir mudanças
  não relacionadas.

Não use `dart format` em arquivo inteiro para um patch mínimo quando
isso alterar código fora do escopo.

Quando escrever arquivo por PowerShell, prefira UTF-8 sem BOM.

## Flutter

Após alteração Dart relevante, execute os checks adequados ao escopo.

Não modifique múltiplas telas/provedores apenas para "limpar" código
durante uma etapa funcional específica.

## Falhas

Se um teste falhar:

1. diagnostique a causa;
2. determine se é código, teste ou ambiente;
3. preserve as alterações válidas;
4. corrija somente o necessário;
5. execute novamente os testes relevantes.

Não esconda testes falhando.

Não modifique testes apenas para fazê-los passar quando o comportamento
real estiver incorreto.

## Autonomia

Pode executar autonomamente, dentro do escopo já aprovado:

- leitura e auditoria de código;
- edição local;
- criação/ajuste de testes;
- execução de Node, Flutter, Dart e Emulators;
- diagnóstico de falhas;
- correções diretamente decorrentes da etapa;
- `git diff`;
- commits;
- push da branch de desenvolvimento.

Pare para Rodrigo antes de:

- deploy;
- produção;
- exclusão/migração;
- alteração de secrets reais;
- nova decisão arquitetural não definida;
- mudança de regra de negócio;
- alteração fora da etapa atual;
- ação destrutiva;
- conflito entre documentação e implementação.

## Comunicação

Responda em português.

Se concluir uma etapa, informe de forma objetiva:

- o que foi alterado;
- quais testes passaram;
- qual commit foi criado;
- se houve push;
- qual é a próxima etapa.

Não peça confirmação para cada comando comum.

Não gere grandes scripts para Rodrigo copiar se você puder executar os
comandos diretamente no ambiente Codex.