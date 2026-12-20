## F16-C.5 — evidências e procedimentos reutilizados — 18/12/2026

A publicação HML da F16-C.3 resolveu quota project usando x-goog-user-project: store-connect-hml e exigiu public interno à raiz operacional do Firebase CLI. Procedimento e evidências estão nos registros F16-C.3 abaixo e na documentação F16-C. A homologação manual 11/11 foi informada pelo proprietário. Para o build final, registrar hashes antes/depois e inventário separado do artefato; não inferir aprovação de runtime PROD da compilação. Manifesto: deploy/f16/PROD_RELEASE_MANIFEST.json. Nenhum serviço remoto alterado neste ciclo.\r\n\r\n# Histórico de problemas e soluções — referência F16-C

## F16-C.3 — diretório Hosting HML corrigido

O 403 de consulta Hosting foi resolvido com `x-goog-user-project: store-connect-hml` sem alterar credenciais. A recusa anterior do Firebase CLI ocorreu porque o diretório public estava fora do projeto operacional. Solução comprovada: copiar os 58 artefatos para `C:/Users/rodri/scbuild/f16c3-hosting/public`, conferir hashes e usar `public: public`; deploy exclusivo HML concluído, release 1797627317431000 / versão 5b0bfb089e26036d, hash público igual ao artefato. Sem recompilação ou alterações de Functions/Rules. Prevenção: manter public dentro da raiz operacional e comparar hashes antes do deploy.

## F16-C.3 — quota Hosting e limite de diretório

Consulta Hosting HML com cabeçalho `x-goog-user-project: store-connect-hml` retornou a release e configuração com sucesso, solucionando o 403 de quota sem alterar credenciais. Na tentativa posterior de deploy, Firebase CLI recusou public `../f16c3-hml-build` por estar fora do diretório do projeto. A recusa ocorreu antes de upload; release anterior permaneceu ativa. Não houve retry. Prevenção: preparar public dentro do diretório operacional e verificar hashes antes de executar. Essa solução de diretório ainda não foi executada/homologada.

## F16-C.3 — quota na consulta Hosting HML

Consulta somente leitura da release Hosting HML retornou HTTP 403: credenciais locais sem quota project para firebasehosting.googleapis.com. Em ciclos anteriores, o cabeçalho x-goog-user-project resolveu condição semelhante na API Rules; sua aplicação à API Hosting nesta tentativa não foi executada nem comprovada. Interrupção sem retry. Nenhuma publicação, build ou alteração de credenciais. Registrar solução apenas após validação.

## F16-C.2 — omissões do manifesto corrigidas

Manifesto de 280 entradas omitia módulos financeiros existentes porque o rastreador ignorava imports package:store_connect e alternativas condicionais. Solução: scanner passa a resolver esses imports, inclui todos os fontes lib/web/assets e asserts explícitos de presença financeira. Resultado local: 297 entradas, 192 fontes Dart resolvidos; nenhuma alteração funcional. Manter asserts de cobertura e validar composição com imports de pacote para evitar recorrência. Sem commit/publicação neste ciclo.

## F16-C.2 — executor Chrome bloqueado, ainda não corrigido

Teste integrado novo ficou em loading; console do Chrome temporário apontou HTTP 404 para localhost:56121/canvaskit/chromium/canvaskit.js e canvaskit.wasm. Arquivos confirmados existentes no SDK Flutter3.32.6. Ponto de falha comprovado: serviço local dos assets do renderer; causa interna do roteamento não determinada. Não atribuir falha à candidata, Auth ou App Check. Execução interrompida, sem retry, sem build e sem aprovação das asserções. Ação mínima futura: corrigir o mapeamento local para os assets oficiais e concluir o teste antes do build. Nenhuma correção experimental aplicada.

## F16-C — composição e fixture de preservação

Ao validar a tela original preservada, o verificador leu o caminho de manifesto que apontava para o arquivo de trabalho já substituído pelo adaptador. A comparação falhou por referência mutável, sem demonstrar alteração da tela preservada. Correção no verificador: ler a referência imutável por git show HEAD; comparação byte a byte após normalização de newline e renomeação permaneceu exigida. Verificador passou; sem mudança das asserções. Usar sempre manifesto e origem imutável ao testar composições sobrepostas.

O histórico homologado anterior permanece na branch feat/f16a-admissao-f15, commit 56ac2bc987f92cba32659502558380e85f4a5774, docs/codex/HISTORICO_PROBLEMAS_SOLUCOES.md.

## Identificação do endpoint PROD

Problema: consulta confirmSaleV2 GEN_2/us-central1 em PROD retornou 404. Resolução documental e somente leitura: contrato Web publicado e inventário F10 identificam confirmVariantSaleV1, protocolos 3/5, GEN_2/us-central1, revisão confirmvariantsalev1-00007-baw, confirmada ACTIVE por describe. Não se atribui o 404 a credenciais ou indisponibilidade do checkout. Prevenção: recuperar o nome do contrato do cliente e inventário de publicação antes de consultar recurso remoto. Nenhum teste comercial realizado.

## F16-D — preflight piloto PROD interrompido antes de publicar

Janela confirmada pelo proprietário. Branch feat/f16c-piloto-prod e HEAD local/remoto 76cdb2cb045e28fda42ba61fca10eface5f9ad1a confirmados. Manifesto 72EEBD528FD5995BB94617D42EA22B5909B719F4B3BFFAE1FFBA098E7CE2FC90. Os 58 arquivos Web e 29 arquivos de publicação correspondem ao manifesto. Hosting store-connect-app release 1796527627441000 e versão cd8adcfe5530718b com rewrite para index.html. Ruleset 3d53ed70-91ad-480d-94b6-5b471650d308. confirmVariantSaleV1 ACTIVE em confirmvariantsalev1-00007-baw. As três Functions F15 ainda não existem. Identidades canônicas das duas lojas confirmadas e ambos os documentos f15Admission ausentes.

Impedimento de escopo: o código do Firebase CLI instalado executa setInvokerCreate com public para criação de callable Gen2. A operação chama setIamPolicy no serviço Cloud Run correspondente para definir roles/run.invoker. A F16-D proíbe alterar IAM. A sequência foi interrompida antes da publicação de Rules, Functions ou Hosting. Nenhuma loja admitida. Para retomar, definir expressamente se a autorização inclui a configuração IAM de invocação gerada pelo CLI, limitada aos três novos serviços. App Check e Auth do aplicativo devem ser preservados. Nenhum build, commit ou alteração remota.

## F16-D — retomada interrompida após publicação de Rules

O proprietário autorizou explicitamente a configuração roles/run.invoker com allUsers exclusivamente nos três novos serviços callable Gen2, mantendo Auth, App Check e as admissões. Janela PROD reconfirmada. Hashes dos 58 arquivos Web e 29 arquivos de publicação e baseline revalidados. Pacote exige Auth, App Check, autorização de vínculo e admissão nominal.

Rules publicadas em store-connect-app. Ruleset ativo projects/store-connect-app/rulesets/2e330ca8-b693-4e45-b2fd-88a0a5cae32c, conteúdo comparado ao arquivo congelado PASS. Referência anterior 3d53ed70-91ad-480d-94b6-5b471650d308.

Uma tentativa de deploy somente das três Functions falhou ao analisar o pacote operacional antes da criação: firebase-functions ausente em node_modules; log registra MODULE_NOT_FOUND. A pasta operacional recebeu os 29 arquivos congelados, sem dependências instaladas. As três Functions retornaram HTTP 404 na verificação posterior, portanto nenhuma política de invocação foi aplicada nelas. Hosting continua release 1796527627441000 / versão cd8adcfe5530718b. Ambas as admissões permanecem ausentes e a Function confirmVariantSaleV1 continua ACTIVE na revisão confirmvariantsalev1-00007-baw. Nenhuma venda ou admissão foi realizada.

A publicação foi interrompida conforme exigido diante da falha, sem retry ou rollback. Necessário preparar as dependências exatas do package-lock na pasta operacional isolada, verificar integridade e obter autorização de retomada da tentativa após erro. Auth e App Check permanecem sem alterações, conforme escopo executado.

## F16-D — preparação de dependências operacionais

A tentativa anterior falhou com MODULE_NOT_FOUND para firebase-functions porque a cópia operacional continha os arquivos congelados e não continha node_modules. Em retomada autorizada, Node 22.23.2 executou npm ci --ignore-scripts --no-audit --no-fund exclusivamente na pasta C:/Users/rodri/scbuild/f16d-prod-pilot/functions. Instalação concluída, 322 pacotes. firebase-functions, firebase-admin e axios resolvem localmente. O carregamento de index.js exporta somente getCashDayStateV1, getF15AdmissionV1 e recordCashCheckV1, sem invocar operações remotas. package.json e package-lock.json mantiveram os hashes do manifesto. Os 29 arquivos de publicação foram conferidos.

Em publicações futuras, preparar dependências pelo lock em pasta operacional isolada e conferir resolução dos módulos, exports e hashes antes do deploy.

## F16-D — Functions criadas, consulta IAM interrompida

O deploy seletivo autorizado criou as três Functions. Estado consultado ACTIVE: getF15AdmissionV1 revisão getf15admissionv1-00001-tax, getCashDayStateV1 revisão getcashdaystatev1-00001-yaj e recordCashCheckV1 revisão recordcashcheckv1-00001-xap. Ruleset F16 ativa 2e330ca8-b693-4e45-b2fd-88a0a5cae32c. Hosting continua release 1796527627441000 e versão cd8adcfe5530718b. Admissões das duas lojas ausentes.

A primeira consulta de política IAM usou URL v1 incorreta com projects/locations/services e retornou 404. A política aplicada não foi comprovada por leitura. Conforme a instrução de interrupção diante de erro, não foi repetida a consulta nem publicado Hosting. A validação de negação e as admissões permanecem pendentes. Não houve rollback ou venda.

F16-D: a consulta REST anterior usou caminho incorreto. A leitura foi resolvida com gcloud run services get-iam-policy --project store-connect-app --region us-central1 para os três serviços Cloud Run. Cada política retornou roles/run.invoker com allUsers, conforme exceção autorizada. Três chamadas sem Auth e App Check retornaram HTTP 401 UNAUTHENTICATED. Os controles individuais ainda exigem validação integrada legítima.


## F16-D — Hosting publicado, validação interrompida

O proprietário autorizou a alteração de sequência para publicar Hosting com admissões ausentes e validar as barreiras antes de habilitar AMINAH. Release PROD 1797651670157000, versão 8af44f9d44aa9f7c. main.dart.js HTTP 200 e SHA-256 8958B6205852C04352B8FA9AF226FA1F81E545248EAD26DF65551CE120499B68 igual ao congelado. Cópia operacional e deploy de 58 arquivos confirmados. Baseline anterior release 1796527627441000 / versão cd8adcfe5530718b.

A consulta da página inicial não foi completada porque o comando PowerShell tentou escrever na variável reservada HOME. A execução foi interrompida diante do erro, sem retry ou rollback. Para evitar recorrência usar uma variável de tarefa com outro nome. Fallback, negativas individuais de App Check e admissão, validação de compatibilidade e habilitação de AMINAH permanecem pendentes. As admissões estavam ausentes antes da publicação.

F16-D: página inicial PROD HTTP 200 usando pageResponse, evitando a variável reservada HOME. A AMINAH abriu visualmente Caixa — movimentações, sem gravações. Não se confirmou a versão executada na sessão. Consulta sanitizada dos logs de admissão falhou INVALID_ARGUMENT por filtro de timestamp malformado. Negativas individuais continuam pendentes. Execução interrompida sem retry.


## F16-D — AMINAH admitida e domínio oficial Web PROD

O proprietário informou duas chamadas getF15AdmissionV1 em 19/12/2026 às 02:43:02 e 02:46:12 BRT no domínio https://app.storeconnect.com.br/, com HTTP 200, Auth VALID, App Check VALID, identificação AMINAH e enabled=false. Informou que o domínio padrão store-connect-app.web.app não consta dos domínios autorizados da chave reCAPTCHA Enterprise PROD, explicando o sintoma anteriormente observado de HTTP 401 UNAUTHENTICATED, Auth VALID e App Check MISSING. A utilização do domínio oficial resolveu o acesso segundo a homologação do proprietário. Não se modificou a configuração da chave. Utilizar o domínio oficial nas homologações Web PROD.

A autorização de 19/12 permitiu ativação individual da loja yeq1EoG6PNUseAEojwa8. Leitura anterior confirmou documento f15Admission ausente. Executado o procedimento tools/f16c-f15-prod-admission.cjs, mode admit, maxAttempts 1, create com precondição de inexistência, no projeto store-connect-app. Retorno enabled=true e leitura independente confirmaram schemaVersion 1, projeto, storeId e enabled=true. CONECT_FARMA permanece sem documento de admissão. Nenhum dado comercial ou outra permissão foi alterado por essa operação.

Os resultados de Auth e App Check acima foram informados pelo proprietário e não repetidos pelo agente. As negativas individuais de App Check e da Function financeira para loja sem admissão, antes solicitadas, não foram comprovadas por este agente. A aprovação funcional do novo módulo AMINAH continua pendente de homologação manual. A CONECT_FARMA aguarda aprovação da AMINAH.

F16-D — confirmação posterior: leitura atual confirmou f15Admission AMINAH schema 1 e enabled=true no projeto store-connect-app; CONECT_FARMA permanece ausente. Nenhuma nova transição. Evidências do proprietário registradas anteriormente: HTTP 200, Auth VALID, App Check VALID e enabled=false antes da ativação no domínio oficial https://app.storeconnect.com.br/, às 02:43:02 e 02:46:12 BRT em 19/12/2026. O HTTP 401 anterior com Auth VALID e App Check MISSING ocorreu no domínio Firebase padrão, informado pelo proprietário como não autorizado na chave reCAPTCHA Enterprise. Usar domínio oficial nas homologações Web PROD. Negativas individuais antes solicitadas continuam não comprovadas pelo agente; homologação manual da AMINAH pendente.


## BUG-002 — transição do caixa
ManualCashScreen apresentava LegacyManualCashScreen enquanto a consulta assíncrona de admissão ainda não havia terminado, porque _cash começava nulo. A tela agora apresenta progresso neutro durante a consulta e escolhe F15 ou legado após a resposta. Falha continua retornando false em confirmF15Admission. A revalidação do leitor financeiro em produção permanece independente para proteger acesso. Não há cache persistente de admissão. Correção local aguardando publicação e homologação.
F16 BUG-002 — tentativa de validação pré-publicação: o teste test/f16c2_web_integration_test.dart falhou em setUpAll com core/duplicate-app, antes dos cenários. Build e publicação não realizados. Não há aprovação dos quatro estados nesta execução.

BUG-002 fixture — core/duplicate-app: setupFirebaseCoreMocks cria app padrão com apiKey 123 e a fixture fornecia options sintéticas diferentes. Firebase rejeita a divergência. A fixture agora inicia com lista vazia e devolve as opções sintéticas solicitadas. A inicialização passou. O teste seguinte falhou ao esperar Gestão de caixa habilitada. Causa dessa falha ainda não determinada. Build e publicação não realizados.

BUG-002 continuação: saída disponível da última execução registra somente ausência do widget Gestão de caixa após cenário habilitado. O trecho da falha foi truncado e não preserva a árvore de widgets nem o motivo de confirmF15Admission retornar false. A comparação da fixture e do contrato não permite distinguir falha funcional de falha de simulação. A execução anterior Chrome F16-C.2 não alcançou asserções. Causa indeterminada; publicação interrompida conforme critério do proprietário.

BUG-002 execução posterior: cenário direcionado falhou na linha 73 da fixture, pois não encontrou Gestão de caixa, código de saída 1. Log integral salvo em C:/Users/rodri/Documents/ChatGPT/Store&Connect/BUG002_TESTE_COMPLETO.log. O log não revela resposta da admissão nem árvore completa. Causa permanece indeterminada. Interrompido diante da falha, sem build ou publicação.

BUG-002 execução instrumentada atual: ADMISSION=false e CALLS=[] no cenário habilitado. A asserção de Gestão de caixa falhou, exit 1. Nenhuma chamada chegou à fixture Functions. Motivo anterior à chamada ainda não comprovado. Log integral BUG002_TESTE_INSTRUMENTADO.log. Interrompido conforme instrução, sem build ou publicação.

## BUG-002 — encerramento funcional em 20/12/2026

Status RESOLVIDO E HOMOLOGADO EM HML E PROD. _cash inicialmente nulo era interpretado por build como indicação para exibir LegacyManualCashScreen enquanto a admissão ainda estava pendente. manual_cash_screen.dart passou a usar _loadingAdmission e estado neutro. A resposta continua direcionando lojas admitidas ao painel e as demais ao legado, preservando contrato, isolamento, geração, controlador e serviços financeiros. Antes de investigar regressão semelhante consultar este histórico e a base funcional PROD.

HML release 1797762570333000 versão 29530f24c214a0da e PROD release 1797763354761000 versão af92bc7f027bc1e6, main.dart.js SHA-256 7B2A82939650EE93C60ED68D0313F10B6CCCF8691C8DAF652B073A6F6F03F458. Análise estática, builds, homologação HML e fallback HML aprovados. Proprietário aprovou 8/8 em PROD: acesso às duas lojas, abertura sem tela antiga, painel, valores, histórico, PDF quando disponível e aberturas sucessivas. F16 concluída funcionalmente. Admissões preservadas e negativas de App Check e admissão aprovadas conforme evidências F16-D.

Ocorrências de teste: PATH selecionou SDK incompatível, uso explícito Flutter 3.32.6 adotado; fixture UserPlatform e localizador ambíguo ajustados; ausência da chamada simulada getCashDayStateV1 segue sem causa comprovada; timeout Chrome permanece registrado. Teste integrado completo permanece pendência técnica não bloqueante, sem PASS. BUG-001 resolvido e homologado conforme registro anterior. F17 aguarda início.