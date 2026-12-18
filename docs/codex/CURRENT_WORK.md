## F16-A — publicação HML parcial interrompida pelo CLI — 18/12/2026

O proprietário confirmou a janela Web HML livre de operações afetadas. A comparação de 259 fontes/entradas Web identificou somente os três arquivos Dart esperados. A chave pública Enterprise registrada foi confirmada no artefato. Uma compilação Web terminou com sucesso. Os 58 arquivos preparados foram conferidos por SHA-256. main.dart.js 7BBC908F32F0F37A880DAAF9852DCB470197286C89693A6BE4CC2534C5A9948D.

A release Hosting anterior 1797567144795000, versão a948d835690f838c, permanece LIVE. Rotas, cabeçalhos e rewrites foram conferidos. O artefato novo está preparado em C:\Users\rodri\scbuild\f16a-saldo-web-hml, ainda sem publicação.

Uma tentativa seletiva das Functions getCashDayStateV1 e recordCashCheckV1 informou sucesso nas duas atualizações, mas o CLI terminou com código 1 ao não conseguir configurar a política de limpeza de imagens em us-central1. Não houve retry, --force, alteração de política ou rollback. A instrução de interrupção diante de erro foi aplicada.

As duas Functions foram consultadas após a falha e estão ACTIVE. Revisões getcashdaystatev1-00004-pux e recordcashcheckv1-00004-yow, gerações 1797571924173485 e 1797571958992206. Os hashes da fonte cashDayV1.js publicados correspondem à candidata 6B6C09434393E534D5B63EC5108D7E87A9F6E300CE88E79FB55068A17B3C0184. getF15AdmissionV1 permanece na revisão anterior. Fontes anteriores das duas Functions tinham gerações 1797518762240989 e 1797518763027531.

A publicação Web ainda não ocorreu. A sessão autenticada da nova versão, leituras financeiras integradas, contagem confirmada, conferência definitiva, histórico/PDF, busca COD, negativa, isolamento e desativação ainda precisam de comprovação. Nenhuma venda ou abertura foi alterada. PROD, Rules, IAM, App Check, operações pendentes e dispositivos protegidos não foram alterados pelo ciclo.

FUNCTIONS_HML_PUBLICADAS=DUAS_ACTIVE_HASH_CONFIRMADO
HOSTING_HML_PUBLICADO=NAO
VERSAO_EXECUTADA=ANTERIOR_NAO_REVALIDADA
AUTH_APP_CHECK=NAO_REVALIDADOS_NESTE_CICLO
SALDO_INICIAL_OPCIONAL=LOCAL_PASS_HML_INTEGRADO_PENDENTE
SALDO_ESPERADO=LOCAL_1200_CENTAVOS
CONFERENCIA_SEM_ABERTURA=SIMULADA_PASS
CONFERENCIA_DEFINITIVA_PERSISTIDA=NAO
HISTORICO_PDF=PENDENTE_HML
BUSCA_COD=PENDENTE
NEGATIVA_INTEGRADA_F15=PENDENTE
ISOLAMENTO_ENTRE_LOJAS=PENDENTE
DESATIVACAO_INDIVIDUAL=PENDENTE
COMPATIBILIDADE=PENDENTE
VENDAS_PRESERVADAS=SIM
PROD_PRESERVADO=SIM
OPERACOES_PENDENTES_PRESERVADAS=SIM
DISPOSITIVOS_PROTEGIDOS_PRESERVADOS=SIM
HOMOLOGACAO_INTEGRADA_F16A=INTERROMPIDA_ERRO_CLI_LIMPEZA
PRONTO_PARA_PREPARACAO_PILOTO_PROD=NAO
DOCUMENTACAO_ATUALIZADA=PASS

## F16-A — saldo inicial opcional — correção local de 18/12/2026

A fonte publicada da Function getCashDayStateV1 em HML (geração 1797518762240989) mantinha openingCents e expectedCash nulos sem declaração, mesmo quando a projeção física estava completa. A Function equivalente não existe em PROD. A referência PROD F10 não contém o contrato F15 de conferência; o contrato F15 HML existente foi preservado.

Consulta somente leitura da Loja Modelo em 18/12, no intervalo civil de São Paulo, retornou três vendas pagas e classificadas, R$ 12,00 em dinheiro e R$ 34,00 em débito. As consultas de cash_flow por createdAt e occurredAt retornaram zero, e o documento cashChecks/day:2026-12-18 estava ausente. A causa é a projeção HML, com ausência comprovada de declaração.

Na candidata local, a projeção autoritativa usa zero para abertura ausente somente quando a composição física é válida. Mantém a declaração existente e conserva saldo esperado indeterminado para valores não classificados ou falhas. A conferência recusa referência incompleta no servidor e na interface. Nenhum documento de abertura é criado automaticamente. O cálculo é compartilhado pelo resumo, painel, diálogo, snapshot de histórico e PDF. Registros históricos não foram alterados.

Testes locais passaram em seis cenários Node, incluindo transação simulada de conferência sem abertura, recusa de referência incompleta, valores declarados e separação dos pagamentos. Três testes Flutter passaram para referência autoritativa, prévia e geração de PDF. O fechamento real HML não foi registrado nesta etapa.

Componentes a publicar somente mediante autorização posterior são as Functions HML getCashDayStateV1 e recordCashCheckV1, com a fonte compartilhada corrigida, e a interface Web HML para a proteção visual. Não houve build, publicação, alteração de dados ou de PROD nesta etapa. As vendas e operações protegidas permanecem preservadas.

CAUSA_COMPROVADA=PROJECAO_BACKEND_SEM_ABERTURA
SALDO_INICIAL_ESPERADO_CENTAVOS=0
MOVIMENTO_LIQUIDO_CENTAVOS=1200
SALDO_ESPERADO_CENTAVOS=1200
CORRECAO_LOCAL=BACKEND_E_FLUTTER
TESTES_NODE=6_PASS
TESTES_FLUTTER=3_PASS
CONFERENCIA_LOCAL=SIMULADA_PASS
CONFERENCIA_REAL_HML=PENDENTE
PUBLICACAO=NAO
PROD_PRESERVADO=SIM
DOCUMENTACAO_ATUALIZADA=PASS

# Estado vigente F10 - consolidacao 03/12/2026

Branch: feat/f10-android-1.0.9-53. Referencia de app: ef59c654. Backend PROD publicado e homologado na CONECT_FARMA: SHA68bef5365622b7f0fd35443b1d279fa82d4fce3118093f000558b58417cf7688. Fontes canonicos das dez Functions: deploy/f10/prod/functions; HML separado em deploy/f10/hml/functions. Nao substituir o functions/index.js global pelo index seletivo.
Web ambas lojas ativa; Android1.0.9(53) publicado pelo proprietario; CONECT_FARMA16 itens aprovados pelo proprietario; AMINAH Android4 habilitado, validacao comercial real pendente. Backlog de cinco melhorias somente para HML. Infraestrutura e dados nao sao alterados por esta consolidacao.
Flutter3.32.6/Dart3.8.1, ambiente Windows e lock fixados. Ler AGENTS.md e deploy/f10/RECOVERY.txt. Documentos historicos abaixo nao substituem este estado atual.

# Store&Connect — Contexto ativo do Codex

Atualizado em: 15/09/2026

Este arquivo registra onde o desenvolvimento está no momento.
O Git é sempre a autoridade sobre o HEAD atual.

## Estado atual — F7.8-C2

Base conferida: `4797e1b`, branch `feat/f7-intelligent-catalog`, Git limpo.
Implementada localmente somente `getCatalogRequest({requestId})`, exportada
no módulo de catálogo e no index, conforme contrato aprovado F7.8-B/C2.
Autorização igual à listagem; consulta restrita ao pai da própria loja e
seus itens, ordenados por ID crescente, sem paginação ou enriquecimento.
Resposta explícita preserva os snapshots e serializa timestamps em ISO UTC
ou null. Dados estruturais inválidos, produto duplicado nos itens ou
itemCount divergente rejeitam o detalhe inteiro com internal genérico.
Nenhuma escrita, mudança de status, estoque ou Flutter. F7.8-D não iniciada.
Sem commit, push ou deploy nesta etapa.
Validação: novo teste isolado aprovado; runner encontrou nove arquivos e
a suíte oficial passou 9/9 no Firestore Emulator com JDK 21. Checks Node
dos três JS e git diff --check aprovados. Regressão anterior preservada.

## Checkpoint anterior — F7.8-C1

Esta seção prevalece sobre os registros históricos abaixo.
F7.7 concluída e validada em produção conforme informado por Rodrigo;
`submitPublicCatalogSelection` já está exportada no index.
F7.8-A auditada; contrato F7.8-B aprovado. F7.8-C1 implementa localmente
somente `listCatalogRequests`, exportada no módulo e no index, sem deploy.

- Autorização semanticamente igual a `listCatalogs`, sem bloqueio por assinatura.
- Entrada ausente, null ou objeto vazio; outros payloads são rejeitados.
- Leitura exclusiva dos 50 pais mais recentes por `createdAt DESC` em
  `stores/{storeId}/catalogRequests`, sem paginação ou enriquecimento.
- Resposta explícita com requestId e os oito campos persistidos do pai.
- Campos estruturais inválidos geram erro internal genérico; timestamps
  inválidos/ausentes retornam null. Documentos sem createdAt são omitidos
  pela ordenação do Firestore.
- Sem escrita, atualização de status, leitura de itens ou integração Flutter.
- Novo teste: `functions/tests/catalog/listCatalogRequests.emulator.test.js`.
- Validação: teste isolado aprovado; regressão oficial 8/8 no Emulator com
  JDK 21; checks de sintaxe Node e git diff --check aprovados.
- F7.8-C2 / getCatalogRequest não iniciada. Sem commit, push ou deploy nesta etapa.

## Branch

`feat/f7-intelligent-catalog`

Baseline antes da configuração do Codex:

`8176add feat(f7): validar submit publico do catalogo`

Naquele checkpoint:

- Local = Origin;
- Git limpo;
- nenhum deploy da nova Function;
- `submitPublicCatalogSelection` não estava exportada em
  `functions/index.js`.

## Projeto atual

F7 — Catálogo Inteligente e Compartilhamento de Produtos.

Etapas:

- F7.1 concluída — arquitetura/modelo;
- F7.2 concluída — backend seguro de criação;
- F7.3 concluída — seleção de produtos;
- F7.4 concluída — link público temporário;
- F7.5 concluída — página pública responsiva;
- F7.5-P implementação concluída, com auditorias específicas documentadas;
- F7.6 concluída — seleção pública de quantidades;
- F7.7 em andamento — resumo e envio;
- F7.8 pendente — recebimento interno;
- F7.9 pendente — expiração/bloqueio/retenção;
- F7.10 pendente — testes completos;
- F7.11 pendente — demo comercial.

## F7.7 já concluído

### A — contrato/auditoria

Concluído.

Contrato público definido:

cliente envia somente:

- `publicSlug`;
- `publicToken`;
- `items[{productId, quantity}]`.

Cliente não é autoridade para:

- storeId;
- catalogId;
- nome;
- preço;
- estoque;
- imagem;
- categoria;
- subtotal;
- total.

### B — resumo local

Concluído.

Inclui:

- resumo da seleção;
- total local;
- CTA mobile;
- cabeçalho compacto.

### C — validação segura do backend

Concluído e checkpointado em:

`8176add`

Function no módulo:

`submitPublicCatalogSelection`

Arquivo:

`functions/catalog/createCatalog.js`

No checkpoint C, ela:

- valida slug/token;
- limita seleção a `MAX_PRODUCTS = 200`;
- valida quantidade inteira positiva;
- bloqueia productId duplicado;
- resolve store/catalog pelo hash do token;
- confirma slug e hash;
- confirma assinatura permitida;
- confirma catálogo ativo e não expirado;
- confirma pertencimento do produto ao catálogo;
- reconsulta produto atual;
- bloqueia produto inexistente;
- bloqueia produto arquivado;
- reconsulta estoque atual;
- bloqueia quantidade indisponível;
- usa preço atual do servidor;
- NÃO persiste solicitação;
- NÃO reserva estoque;
- NÃO decrementa estoque.

Teste:

`functions/tests/catalog/submitPublicCatalogSelection.emulator.test.js`

Regressão validada:

`6/6`

## Estado proposital atual

`submitPublicCatalogSelection` está exportada pelo módulo
`functions/catalog/createCatalog.js`, mas ainda NÃO está exposta em
`functions/index.js`.

Portanto ela ainda não deve ser considerada publicada em produção.

Não adicionar ao `functions/index.js` e não fazer deploy até a etapa
correta e autorização explícita de Rodrigo.

## F7.7-D — persistência segura da solicitação

Concluída localmente, sem publicação da Function ou deploy.

- Coleção: `stores/{storeId}/catalogRequests/{requestId}`.
- Itens: subcoleção `items/{itemId}`; ambos os IDs gerados pelo Firestore.
- Pai: `catalogId`, `status: pending`, `itemCount`, `totalUnits`,
  `totalAmount`, `createdAt`, `updatedAt`, `source: public_catalog`.
- Timestamps gerados pelo servidor.
- Item: `productId`, `name`, `quantity`, `price`, `subtotal`.
- Nome e preço vêm do produto atual reconsultado pelo backend.
- Preço deve ser número finito não negativo; zero explícito é permitido.
  Nome vazio e preço ausente/inválido são rejeitados.
- Arredondamento unitário: `Math.round(price * 100)`, seguindo o padrão
  monetário existente. Subtotais e total são calculados em centavos;
  valores persistidos/retornados usam unidade monetária com duas casas.
  Quantidades, centavos e somas precisam permanecer em inteiros seguros.
- Gravação em batch atômico após revalidação: pai e todos os itens,
  ou nenhum deles. Sem alteração de estoque, lotes ou vendas.
- Retorno: `success`, `requestId`, `validatedItemCount`, `totalUnits`,
  `totalAmount`. Sem storeId/catalogId nem token público.
- Solicitação anônima, sem vínculo com customers, sem imagem ou título
  adicional no snapshot nesta etapa.

### Limitações preservadas

- Reenvios independentes podem criar novas solicitações; sem chave de
  idempotência. Prevenção de clique duplo fica para F7.7-E.
- Leituras e escrita não são uma transação conjunta: o snapshot registra
  disponibilidade observada, sem reserva ou garantia futura.
- Sem integração Flutter de envio, recebimento interno, transições de
  status, retenção ou limpeza.
- Function permanece fora de `functions/index.js`.
- Rules não alteradas. O repositório não fornece regras Firestore;
  a suíte com Admin SDK não comprova permissões de clientes diretos.
  A fonte oficial das rules continua pendente para auditoria de acesso.

### Validação

`npm run test:catalog` no Firestore Emulator com JDK 21: 6/6 arquivos.
Cobertura inclui snapshot atual, campos públicos forjados, contrato de
retorno, centavos, dados inválidos, limites numéricos, rollback de batch,
reenvios, limite de 200 itens e ausência de venda/alteração de estoque.
Checks de sintaxe Node e `git diff --check` aprovados.

## F7.7-E — integração Flutter do envio público

Implementação local concluída, sem publicação ou deploy.

- O resumo local existente oferece a ação Enviar.
- Usa `FirebaseFunctions.instance.httpsCallable`, com timeout de 30 segundos,
  seguindo o padrão existente da tela.
- Envia exclusivamente `publicSlug`, `publicToken` e
  `items[{productId, quantity}]`.
- O resumo mantém um snapshot estável durante sua abertura; refresh de
  lifecycle não altera a seleção por trás do diálogo.
- Envio em andamento bloqueia chamadas duplicadas, mostra Enviando e impede
  fechar o diálogo por Voltar/back. Nenhuma chave de idempotência foi criada.
- Sucesso exige confirmação do backend e requestId válido; fecha o resumo,
  limpa a seleção, sai do modo de seleção e confirma solicitação enviada.
  Não cria venda, não reserva e não reduz estoque.
- Erros transitórios ou resposta não confirmada preservam o resumo/seleção,
  mostram mensagem amigável e liberam nova tentativa.
- Erros estruturados de produto/estoque reconciliam a seleção antes do
  refresh existente. availableQuantity limita a quantidade; produtos
  inelegíveis são removidos da seleção. Se o refresh falhar, o ajuste
  conhecido pelo erro do servidor permanece.
- Erros de catálogo provocam refresh pelo caminho existente, que determina
  o estado público de catálogo expirado/inativo/indisponível.
- Backend, contrato F7.7-D e `functions/index.js` não foram alterados.

### Validação e limites

- `flutter analyze --no-pub lib/screens/public/public_catalog_screen.dart test/public_catalog_submission_test.dart`: sem problemas.
- `flutter test --no-pub test/public_catalog_submission_test.dart`: 15 testes passaram.
- Testes de widgets usam canal Firebase simulado, sem acesso a produção:
  payload, clique duplo, mobile/desktop, lifecycle, sucesso, retry,
  resposta incompleta, reconciliação com/sem refresh, catálogo indisponível
  e desmontagem durante chamada.
- `git diff --check` aprovado.
- A integração ainda não foi validada em dispositivo real com Function
  publicada. `submitPublicCatalogSelection` permanece fora do index.
- Reenvios após resposta perdida ainda podem duplicar solicitações:
  a proteção desta etapa cobre somente chamadas simultâneas.
- F7.8, recebimento interno e deploy não iniciados.

## Próxima etapa

F7.8 — recebimento interno, pendente de nova autorização.

Parada obrigatória após F7.7-E, conforme instrução de Rodrigo.
Não iniciar F7.8 nem publicar a Function automaticamente.
Não fazer deploy e não tocar produção.

## Fluxo desejado

Enquanto a próxima ação estiver definida:

auditar
-> implementar pequena etapa
-> testar
-> corrigir se necessário
-> validar diff
-> commit
-> push
-> avançar.

Rodrigo deve ser interrompido apenas nos gates definidos em `AGENTS.md`.

## Documentação de referência

Ler principalmente:

`docs/catalog/F7_CATALOGO_INTELIGENTE.md`

Também respeitar documentação financeira e demais documentos quando a
alteração tocar suas respectivas áreas.

Não atualizar documentos históricos de outras fases sem necessidade.
---

## OBSERVACAO FINANCEIRA - RECORRENCIA POR FORMA DE PAGAMENTO

Data da decisao: 2026-09-16

### Contexto

Durante a regularizacao das assinaturas legadas do Asaas foi
investigado o comportamento de `billingType`.

O backend publicado no commit `3781b3d` normaliza uma assinatura
ACTIVE antiga para:

`billingType = UNDEFINED`

quando ela passa pelo fluxo `createAsaasSubscription`.

Essa normalizacao atualmente altera somente a assinatura e NAO usa
`updatePendingPayments`.

### Comportamento comprovado no Sandbox

Foi observado o seguinte comportamento real:

1. uma assinatura Business estava com `billingType = UNDEFINED`;
2. uma cobranca vencida foi paga usando cartao de teste;
3. apos a confirmacao do pagamento, o Asaas voltou a assinatura para
   `CREDIT_CARD`;
4. a cobranca futura ja gerada para 12/10/2026 tambem apareceu como
   `CREDIT_CARD`.

Portanto, no teste realizado, escolher cartao fez o Asaas manter o
cartao como forma recorrente para a assinatura.

### Teste controlado adicional

Tambem foi comprovado no Sandbox que:

`billingType = UNDEFINED`
+
`updatePendingPayments = true`

aplicados na assinatura fizeram:

- assinatura: `CREDIT_CARD -> UNDEFINED`;
- cobranca futura PENDING: `CREDIT_CARD -> UNDEFINED`;

sem alterar:

- payment ID;
- valor;
- vencimento;
- customer;
- subscription ID;
- externalReference.

Isso demonstra que tecnicamente seria possivel forcar novamente a
escolha da forma de pagamento para a proxima mensalidade.

### Hipotese ainda NAO comprovada

Ainda nao foi validado experimentalmente o comportamento de uma
assinatura quando o cliente escolhe PIX ou boleto em uma cobranca
`UNDEFINED`.

Hipotese a observar:

- pagamento por cartao pode permanecer recorrente no cartao;
- pagamento por PIX/boleto pode manter as proximas cobrancas com
  possibilidade de escolha.

NAO tratar essa hipotese como regra confirmada ate existir teste ou
evidencia real.

### Decisao de produto atual

NAO implementar, neste momento, uma rotina automatica para recolocar
toda assinatura em `UNDEFINED` depois de cada pagamento.

Tambem NAO implementar, neste momento, no webhook de pagamento uma
normalizacao automatica com `updatePendingPayments = true`.

Motivo:

a recorrencia automatica no cartao pode ser um comportamento desejado
pelo proprio cliente, evitando que ele precise escolher novamente a
forma de pagamento todos os meses e reduzindo o risco de esquecimento.

Forcar a escolha mensalmente poderia criar atrito para clientes que
preferem recorrencia automatica.

### Estrategia

Manter o comportamento atual e observar uso/feedback dos clientes.

Reavaliar caso aparecam sinais como:

- clientes querendo escolher a forma de pagamento todos os meses;
- clientes reclamando que o cartao ficou recorrente sem expectativa;
- necessidade de uma configuracao explicita de "pagamento recorrente"
  versus "escolher a cada mensalidade";
- problemas comerciais ou de suporte relacionados ao comportamento.

Uma evolucao futura possivel seria oferecer uma preferencia explicita:

- manter pagamento recorrente;
- perguntar a forma de pagamento a cada mensalidade.

Essa evolucao permanece em BACKLOG e nao faz parte do escopo atual.

### Observacao sobre o teste H_Carl

O caso H_Carl no Sandbox foi alterado manualmente durante o teste
controlado para:

- assinatura `UNDEFINED`;
- cobranca PENDING de 12/10/2026 `UNDEFINED`.

Portanto, esse caso especifico nao deve ser usado para observar
naturalmente se o cartao permaneceria recorrente no proximo ciclo,
pois o estado foi deliberadamente normalizado durante o experimento.

Nenhuma alteracao adicional de codigo foi decidida nesta etapa.
## F16-B — consolidação GitHub da F16-A homologada — 18/12/2026

F16-A homologada em HML foi consolidada seletivamente na branch `feat/f16a-admissao-f15`, baseada em `f3f13a175037accbde843914c236c258f9876c60`. Commit funcional: `f64abb837c7304e2d9eaa40c7eee68fad15037a0`, publicado no GitHub com SHA remoto idêntico. Foram versionados somente fontes F15/F16, Rules correspondentes, testes direcionados, procedimento administrativo restrito, documentação técnica/operacional e AGENTS atualizado. Nenhum build, deploy, Firebase, PROD, HML publicado, Asaas, IAM, dispositivo ou operação protegida foi alterado.

HOMOLOGACAO_F16A=PASS
CONSOLIDACAO_F16A=PASS
VERSIONAMENTO_GITHUB=PASS
BRANCH=feat/f16a-admissao-f15
COMMIT_LOCAL=f64abb837c7304e2d9eaa40c7eee68fad15037a0
COMMIT_REMOTO=f64abb837c7304e2d9eaa40c7eee68fad15037a0
PRONTO_PARA_PREPARACAO_PILOTO_PROD=NAO
## F16-C.1 — procedimento administrativo corrigido localmente

Estado vigente: homologação funcional F16-A preservada. O procedimento Git foi reconciliado com a referência executada em HML: organização/nomes/mensagens diferentes, sem diferença nas guardas ou transições. Acrescentado somente `{maxAttempts: 1}` à transação; nenhuma execução remota da versão corrigida. Dez cenários simulados passaram com `node tools/f16a-f15-admission-toggle.test.cjs`. Preparação PROD permanece etapa posterior.

