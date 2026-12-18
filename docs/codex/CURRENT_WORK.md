## F16-C.5 — candidata PROD local, 18/12/2026

HML release 1797627317431000 / 5b0bfb089e26036d: proprietário informou aprovação manual 11/11. Evidências técnicas anteriores de integridade HML: 261 fontes antes/depois e 58 arquivos publicados. Ver detalhes em docs/f16/F16_C_PREPARACAO_PROD.md.

Composição compartilhada verificada contra 261 entradas HML. Limites nominais PROD e falha/desativação da admissão validados localmente com backend simulado; guarda do leitor PROD e retorno seguro conferidos estaticamente. Build Web PROD único concluído com Flutter 3.32.6, main_prod.dart e defines públicos F11. 261 entradas idênticas antes/depois, 58 arquivos inventariados. SHA-256 main.dart.js 8958B6205852C04352B8FA9AF226FA1F81E545248EAD26DF65551CE120499B68. Manifesto deploy/f16/PROD_RELEASE_MANIFEST.json. Não houve execução comercial PROD nem homologação direta do bundle PROD. Nenhum deploy, alteração Firebase ou acesso a dispositivos. Publicação piloto exige autorização própria.\r\n\r\n## F12-A homologada na CONECT_FARMA — preparação de consolidação — 11/12/2026

Homologação manual informada pelo proprietário em 10/12/2026, Android PROD1.0.12(56), CONECT_FARMA: abertura/utilização do aplicativo, finalização de vendas, pagamento dividido, venda com variantes, oferta de cupom e retorno automático à Nova Venda, com baixa correta do estoque. Não declarar homologação da AMINAH, impressão física ou testes adicionais não comprovados.

Consolidação apenas PREPARADA localmente neste checkout isolado existente, branch feat/f11-consolidacao-prod-54, HEAD c21091f52e58179c7cc2125e924a739d6c3c48b1. Nenhum commit, stage ou push F12-A. Esse commit é a referência F11 anterior; a intermediária PROD55 ainda tinha dez diferenças de fontes/configuração, agora incluídas seletivamente como pré-requisito. O checkout original e seus cinco caminhos staged permanecem protegidos.

A raiz preserva os fontes Android PROD56 efetivamente compilados, com F12-A somente para CONECT_FARMA Android PROD e os dois defines autorizados. AAB oficial SHA256 67995af630d46b096c61adb43402437dc313b210a46839413aab661718c3704d, fora do Git. pubspec.yaml mantém o input histórico1.0.11+55; o build oficial usou explicitamente --build-name=1.0.12 --build-number=56. Reproduzir por deploy/f12/prod56/android/source-manifest.json. HML permanece separado em deploy/f12/hml/android/source-manifest.json; referências F11 históricas preservadas.

Validação desta preparação: Flutter3.32.6 analyze --no-pub, 0 erros, 16 warnings e 253 infos; exit1 pelos avisos mantidos. Seis testes de cupom aprovados após recuperar o auxiliar original e suas duas dependências históricas exatas. Nenhuma asserção alterada. As76 aprovações F12-A e24 testes da candidata controlada são evidências anteriores, não nova execução nem soma de casos únicos.

Próxima etapa: F12-B — cadastro assistido por código de barras, a desenvolver em HML mediante autorização própria. F12-C aguarda conclusão da F12-B. Gestão e fechamento de caixa programados para depois da F12 completa; numeração sugerida no documento ainda provisória. Observabilidade permanece planejada, sem implementação.

A primeira venda continua com latência em observação; não investigar aquecimento, minInstances ou infraestrutura. Nenhuma alteração remota, build APK/AAB, dispositivo, sincronização, recuperação, commit ou push. Preparação aguarda aprovação da seleção e do procedimento Git definitivo.

# Estado vigente F11 — 06/12/2026

Consolidação isolada: feat/f11-consolidacao-prod-54, base ade2c94ea0bb59514a494ecda118b9f296b962ec. Fonte/artefato publicado não é a mesma coisa que homologação comercial.

| Etapa / cronograma | Estado real |
|---|---|
| Desenvolvimento F11-A/F11-B simplificado | Concluído |
| Web HML manual / câmera física Android HML | Aprovadas pelo proprietário |
| Web PROD controlada | Publicada cd8adcfe5530718b / 1796527627441000 |
| Android1.0.10 (54) | Gerado, assinado, validado; enviado pelo proprietário à Play, em análise |
| Homologação comercial Android PROD 54 | Pendente |
| Homologação consolidada Web PROD, duas lojas | Pendente de confirmação |
| Impressão física na impressora AMINAH | Pendente |
| 16 KB | Validação estática aprovada; execução física não comprovada |
| Otimizações de desempenho | Fora desta consolidação; não iniciadas |

Estado/release e reprodução: [registro F11](../releases/f11/RELEASE_1_0_10_54.md). Requisitos: [especificação F11](../etiquetagem/F11_ETIQUETAGEM_E_IDENTIFICACAO_DE_PRODUTOS.md). Fontes Web/Android/HML separados em deploy/f11; helper Android preservado. Nenhuma Function nova ou alteração remota foi necessária na solução simplificada. Não reativar o resolvedor autoritativo anterior.

## Histórico anterior, preservado

# Estado vigente F10 - consolidacao 03/12/2026

Branch: feat/f10-android-1.0.9-53. Referencia de app: ef59c654. Backend PROD publicado e homologado na CONECT_FARMA: SHA68bef5365622b7f0fd35443b1d279fa82d4fce3118093f000558b58417cf7688. Fontes canonicos das dez Functions: deploy/f10/prod/functions; HML separado em deploy/f10/hml/functions. Nao substituir o functions/index.js global pelo index seletivo.
Web ambas lojas ativa; Android1.0.9 (53) publicado pelo proprietario; CONECT_FARMA16 itens aprovados pelo proprietario; AMINAH Android4 habilitado, validacao comercial real pendente. Backlog de cinco melhorias somente para HML. Infraestrutura e dados nao sao alterados por esta consolidacao.
Flutter 3.32.6/Dart 3.8.1, ambiente Windows e lock fixados. Ler AGENTS.md e deploy/f10/RECOVERY.txt. Documentos historicos abaixo nao substituem este estado atual.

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
## F16-C — preparação isolada, interrupção por consulta de endpoint

Referência HML 56ac2bc987f92cba32659502558380e85f4a5774; F16-C.1 resolvida. Base Web PROD confirmada pela API Hosting e hash público contra manifesto F11: release 1796527627441000 / cd8adcfe5530718b. Worktree C:/Users/rodri/.codex/worktrees/f16c/store_connect, branch feat/f16c-piloto-prod, base eddbdd69b4d90546363700c64e89c86ee2c2f74a. Consulta somente leitura de confirmSaleV2 gen2/us-central1 em store-connect-app retornou HTTP 404. Nenhuma composição funcional foi aplicada; necessário recuperar o nome publicado do endpoint pelo inventário existente. Detalhes: docs/f16/F16_C_PREPARACAO_PROD.md. Candidata PROD pendente; PROD/HML intocados.

## F16-C — identificação backend corrigida

confirmVariantSaleV1 GEN_2/us-central1 ACTIVE, revisão confirmvariantsalev1-00007-baw, corresponde ao inventário F10 e ao contrato Web publicado (protocolos 3/5). Fonte canônica deploy/f10/prod/functions/sales/variantSaleV1.js. A consulta anterior ao nome confirmSaleV2 não identificava esse fluxo. Nenhuma invocação comercial. Preparação seletiva ainda incompleta; ver docs/f16/F16_C_PREPARACAO_PROD.md. PROD/HML preservados; nenhum commit/push/build/deploy.

## F16-C — composição funcional local efetivamente preparada

Estado vigente: workspace feat/f16c-piloto-prod contém a base Web PROD F11 materializada seletivamente e os módulos financeiros F15, com checkout PROD preservado, tela original de movimentações preservada para fallback e Rules pontuais derivadas da baseline PROD. Backend seletivo em deploy/f16/prod/functions exporta somente três Functions de caixa. Procedimento administrativo PROD local tools/f16c-f15-prod-admission.cjs, limitado às duas lojas, maxAttempts:1; não executado remotamente. Testes locais: 9 administrativos + 4 fronteira; preservação/imports por verificador; análise direcionada zero erros/warnings, 10 infos. Manifesto: deploy/f16/CANDIDATE_MANIFEST.json. Detalhes e ordem de publicação/reversão: docs/f16/F16_C_PREPARACAO_PROD.md. Necessários build Web e validação da integração; não pronta para publicação. Nenhum commit/push/build/deploy ou escrita Firebase. Checkpoints anteriores são históricos.

## F16-C.2 — validação local e interrupção antes do build

Manifesto corrigido: 297 entradas; omissões anteriores causadas por imports package:store_connect não rastreados. Fontes financeiros presentes; nenhuma alteração funcional necessária. Rules adaptadas PASS em Emulator demo-f16c2, incluindo negações F15/cashChecks, isolamento, legado, PIX e perfil fiscal. Novo teste Chrome inteiramente simulado permaneceu loading e não alcançou asserções: HTTP 404 nos assets locais canvaskit/chromium/canvaskit.js e .wasm, que existem no SDK. Executor interrompido sem retry. BUILD_WEB_PROD=NAO_EXECUTADO; ARTEFATO_CONGELADO=NAO; PRONTO_PARA_PUBLICACAO_PILOTO_PROD=NAO. Corrigir somente o serviço local desses assets para concluir o teste integrado antes de compilar. PROD e HML publicados preservados. Detalhes em docs/f16/F16_C_PREPARACAO_PROD.md; testes preparados não representam aprovação.

## F16-C.2 — retomada CanvasKit, sem alteração funcional

O Flutter possui handler interno para `/canvaskit/` e os arquivos existem no cache, mas a causa dos HTTP 404 do executor Windows não foi demonstrada. O executor F11 anteriormente aprovado usa programa JavaScript próprio e não comprova execução de teste Flutter/CanvasKit. Nenhum retry, alteração do SDK, build ou deploy. Integração Web permanece pendente; Rules Emulator PASS e manifesto 297 entradas reaproveitados. Detalhes em docs/f16/F16_C_PREPARACAO_PROD.md.

## F16-C.2 — build Web local concluído, integração pendente

Sequência alterada por autorização do proprietário: build antes da integração. Uma única compilação Web PROD Flutter 3.32.6 terminou com exit 0 em C:/Users/rodri/scbuild/f16c2-prod-web. 58 arquivos inventariados em C:/Users/rodri/scbuild/f16c2-prod-web-hashes.json; main.dart.js SHA-256 8958B6205852C04352B8FA9AF226FA1F81E545248EAD26DF65551CE120499B68. CanvasKit chromium presente no disco; HTTP e teste integrado não foram executados nesta retomada. Manifesto de fontes mantém SHA-256 02560B56994027A67D266923FBF9AA0590879DD4AB2E602F6339EB2F9F0C05F5. Artifact compilado não equivale a aprovação; PRONTO_PARA_PUBLICACAO_PILOTO_PROD=NAO. PROD/HML preservados; nenhum deploy.

## F16-C.2 — integridade do artefato existente

58/58 hashes coincidem com inventário; manifesto de fontes SHA-256 02560B56994027A67D266923FBF9AA0590879DD4AB2E602F6339EB2F9F0C05F5. Não houve comparação de fontes antes/depois do build. Servidor estático Node em loopback iniciou, mas requisição separada não recebeu resposta; HTTP/MIME e integração continuam pendentes. Nenhum build novo, deploy ou escrita remota. Artefato não homologado/congelado; publicação não pronta. Detalhes em docs/f16/F16_C_PREPARACAO_PROD.md.

## F16-C.2 — HTTP estático informado pelo proprietário

Quatro URLs do build servidas em PowerShell normal foram informadas pelo proprietário como HTTP 200, com MIME/bytes registrados em docs/f16/F16_C_PREPARACAO_PROD.md. Isso não comprova o wrapper Flutter. Executor PowerShell em Downloads registra pré-verificação e interrompe sem iniciar navegador enquanto origem CanvasKit e isolamento remoto não forem comprovados. Homologação funcional permanece pendente.

## F16-C.2 — estratégia de validação das diferenças

Revisão pontual reaproveita homologação F15/F16-A, Rules Emulator, testes administrativos/backend, 58 hashes e HTTP informado pelo proprietário. Permanecem validações da nova tela adaptadora, fallback/falha/desativação, checkout na composição, contratos de conferência/histórico/PDF e BUG-001 no runtime, além da correspondência fontes/artefato sem comparação antes/depois. O teste existente não cobre todos esses critérios. Não foi comprovado mecanismo de navegador isolado com CanvasKit funcional; nenhuma homologação nova é afirmada. Estratégia e alternativa mínima: docs/f16/F16_C_PREPARACAO_PROD.md. Nenhum build ou publicação.

## F16-C — candidata HML equivalente preparada localmente

Fontes isolados em C:/Users/rodri/scbuild/f16c2-hml-equivalente, 261 arquivos conferidos contra manifesto PROD; entrypoint main_hml.dart. Functions HML F15 ACTIVE nas revisões anteriores e hash cashDayV1 corresponde à referência publicada. Rules HML reaproveitáveis segundo evidência anterior; restrição nominal de duas lojas e guarda adicional do leitor são específicas PROD e não comprovadas pelo teste HML. Roteiro na cópia. Não houve build/publicação. Correspondência integral dos fontes ao build PROD não comprovada; necessário build final controlado com manifesto antes/depois mediante autorização. PROD e HML publicados preservados.

## F16-C.3 — preflight HML interrompido

Janela confirmada livre. Dependências preparadas offline com lock obrigatório; 261 fontes HML coincidem com manifesto. Consulta da release Hosting HML retornou HTTP 403 informando projeto de quota ausente nas credenciais locais. Sem retry/build/deploy; release vigente não reconfirmada. Retomada mínima: consulta com projeto de quota HML previamente documentado, mediante orientação posterior. PROD e HML publicados preservados.

## F16-C.3 — build HML concluído, Hosting recusado pelo CLI

O cabeçalho `x-goog-user-project: store-connect-hml` resolveu a consulta Hosting HTTP 403; release anterior 1797576527278000 / 431c9285c6ae80ed e rewrites/cabeçalhos foram obtidos. Build único HML com Flutter 3.32.6 e entrypoint main_hml.dart passou; 261 hashes antes/depois idênticos; 58 arquivos, main.dart.js SHA-256 1B933F7A60904E00F87C9752F7F5B8BB3ABC0C6243A630F161E8E26B894700CA em C:/Users/rodri/scbuild/f16c3-hml-build. A única tentativa de deploy Hosting foi recusada antes de upload: `../f16c3-hml-build is outside of project directory`. Sem retry. Consulta posterior confirmou release anterior ainda ativa. Homologação manual da nova composição pendente. Próxima ação mínima, mediante nova autorização: preparar diretório público dentro do diretório operacional e conferir hashes, preservando o artefato, antes de nova tentativa única. Nenhuma Function/Rules/PROD alterada.

## F16-C.3 — Hosting HML publicado, aguardando homologação manual

Artefato existente copiado para C:/Users/rodri/scbuild/f16c3-hosting/public; 58/58 hashes coincidiram. Janela confirmada pelo proprietário. Uma publicação exclusiva Hosting HML concluiu: release 1797627317431000, versão 5b0bfb089e26036d. SHA-256 público main.dart.js 1B933F7A60904E00F87C9752F7F5B8BB3ABC0C6243A630F161E8E26B894700CA coincide com o artefato; origem HTTP 200; cabeçalhos e rewrites preservados. Homologação manual não realizada; roteiro C:/Users/rodri/scbuild/f16c2-hml-equivalente/ROTEIRO_HOMOLOGACAO.md. Nenhum rebuild, Functions, Rules, admissão ou PROD alterado. Publicação piloto PROD não autorizada.

