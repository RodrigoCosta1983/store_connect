# STORE&CONNECT — Observabilidade e Monitoramento Proativo

**Documento de planejamento | 07/12/2026 | Revisão 1.0**  
**Estado:** proposta documentada; desenvolvimento não iniciado.  
**Fase:** futura, sem numeração ou data de implantação definida.  
**Responsável pela aprovação:** proprietário do Store&Connect.

## 1. Objetivo

Criar capacidade de detectar, compreender e priorizar falhas, lentidão, travamentos e degradações do Store&Connect antes que os lojistas precisem relatá-los. A central deverá apoiar a manutenção preventiva, a qualidade das novas versões e a estabilidade comercial, sem interferir nas operações das lojas.

Observabilidade é a capacidade de compreender o comportamento do sistema por meio de métricas (quanto e com que frequência), registros estruturados (o que ocorreu) e traces ou rastreamentos (em quais etapas ocorreu). Monitoramento proativo utiliza essas evidências para identificar tendências e emitir alertas acionáveis. Nenhum dos dois garante detectar todos os problemas antes dos clientes.

## 2. Contexto e motivação

Durante a homologação F12-A.1, observou-se uma venda HML com quatro produtos que levou aproximadamente 14,5 segundos entre pagamento e oferta do cupom, seguida de uma venda com três produtos de aproximadamente 5 segundos. Uma gravação anterior, de venda subsequente, indicou cerca de 5,5 segundos. O proprietário relatou lentidão recorrente na primeira venda.

As condições de rede, quantidade de produtos e contexto das operações não foram controladas de forma equivalente. Inicialização a frio de Functions, autenticação/App Check, rede, processamento do servidor e persistência local são hipóteses, não causas demonstradas. A decisão do proprietário é manter a latência em observação à medida que as lojas se tornem mais ativas. Não alterar minInstances, criar aquecimento periódico, modificar o checkout ou gerar custos adicionais para investigar essa questão agora.

A F12 segue seu planejamento: A — desempenho e experiência operacional; B — cadastro assistido por código de barras; C — cadastro inteligente mediante consulta externa. O presente documento não modifica essa sequência nem autoriza implementação.

## 3. Princípios obrigatórios

- PROD é a referência funcional; HML é o ambiente de desenvolvimento e homologação, com dados, projetos e credenciais próprios.
- Verificar primeiro o que já existe em PROD e no Firebase/Google Cloud. Reutilizar recursos comprovados antes de construir uma infraestrutura própria.
- Telemetria não é fonte de verdade comercial. Vendas, estoque, pagamentos, assinaturas e documentos fiscais continuam sob seus contratos existentes.
- Monitorar não significa executar operações: alertas não podem reenviar vendas, baixar estoque, reativar lojas, alterar admissões, publicar correções ou modificar PROD automaticamente.
- Coleta de diagnóstico deve ser não bloqueante, limitada, isolada por sessão/ambiente e tolerante a falhas. Uma falha de monitoramento não pode impedir uma venda nem produzir confirmação falsa.
- Preservar dados locais, idempotência e as duas tentativas protegidas no Samsung SM-A115M. Nenhum acesso, limpeza ou recuperação dessas tentativas está autorizado.
- Não instalar dependências, habilitar serviços, mudar permissões ou ampliar despesas sem necessidade demonstrada e aprovação específica.

## 4. Escopo funcional da futura central

| Área | Indicadores e ocorrências desejados |
|---|---|
| Venda e checkout | Tempo pagamento–confirmação, confirmação–cupom, decisão do cupom–Nova Venda; tentativas confirmadas, rejeitadas, incertas, offline e pendentes, sem confundir estados |
| Estoque e sincronização | Idade das pendências, falhas de atualização, atrasos da fila e estados de revisão; somente leitura de evidências permitidas |
| Produtos e variantes | Tempo de abertura, pesquisa, carregamento de imagens e seleção de variantes; erros de carregamento |
| Android e Web | Exceções fatais e não fatais relevantes, travamentos/ANR quando suportados, falhas de inicialização, erros por versão, regressões após publicação |
| Backend Firebase | Duração das Functions, taxa de erros, indisponibilidade, saturação e evidências de inicialização a frio quando disponíveis |
| Firestore e recursos | Leituras, escritas, armazenamento, tráfego e tendência de custos; falhas de comunicação |
| Autenticação e App Check | Falhas por categoria, indisponibilidade e tempo de inicialização; distinguir recusa legítima de incidente |
| Asaas | Falhas e atrasos de webhook, conciliação, cobrança e atualização de assinatura; sem expor valores ou dados de pagadores |
| Fiscal (quando operacional) | Falhas de integração, emissão, rejeições e tempo de resposta; não armazenar conteúdo fiscal na telemetria |
| Futuras integrações | Disponibilidade e latência de consultas externas de produtos, quando F12-C estiver homologada |
| Disponibilidade | Saúde dos serviços e acesso à aplicação; distinguir indisponibilidade, falta de tráfego e falta de telemetria |

Os módulos financeiro, fiscal e de consulta externa serão monitorados somente conforme sua existência e autorização em cada ambiente. Não criar funcionalidades comerciais para atender este planejamento.

## 5. Métricas e medição do desempenho

Definir os pontos de início e término de cada operação; medir duração com relógio monotônico no mesmo processo. Registrar separadamente tempo percebido pelo usuário, tempo de chamada remota, tempo do servidor (quando disponível) e persistência local. Não calcular latência de rede subtraindo medições incompatíveis ou inferir cold start apenas por uma venda lenta.

Para vendas, os pontos prioritários são:

| Marco | Definição |
|---|---|
| T0 | Confirmação da forma de pagamento |
| T1 | Confirmação comercial segura e durável, conforme contrato vigente |
| T2 | Primeiro frame do diálogo de impressão, quando aplicável |
| T3 | Decisão do operador sobre impressão |
| T4 | Nova Venda disponível para atendimento |

Acompanhar T1−T0, T2−T0 e T4−T3; separar o tempo de interação com o serviço de impressão. Caso o cupom não esteja habilitado, usar o marco de retorno sem inventar T2/T3. Resultados não confirmados devem ter classificação própria. Medir número de itens em faixas, plataforma, versão e intervalo desde a venda anterior, sem coletar nomes, CODs ou valores comerciais.

Exibir contagens, taxas com denominador explícito, p50 (mediana), p95 e, com volume suficiente, p99. Informar janela temporal, quantidade de amostras, atraso da coleta e cobertura. Comparar primeira venda/retomada após inatividade com vendas consecutivas, segmentando quando possível por versão e quantidade de itens. Faixas iniciais sugeridas de inatividade: menos de 1 minuto, 1–5, 5–15 e mais de 15 minutos; validar sua utilidade antes de adotá-las.

Uma média baixa não elimina a possibilidade de vendas muito lentas. Uma única medição lenta não comprova regressão. Sem amostras suficientes, exibir “dados insuficientes”, sem indicar que o serviço está saudável por ausência de registros.

## 6. Ferramentas candidatas — reutilização antes de desenvolvimento próprio

| Recurso a avaliar | Finalidade | Condição de adoção |
|---|---|---|
| Firebase Crashlytics | Diagnóstico de falhas Android/Flutter, agrupamento de ocorrências | Validar compatibilidade com a versão Flutter/Gradle existente e símbolos das releases |
| Firebase Performance Monitoring | Traces de operações e tempos percebidos pelo usuário | Verificar suporte real por plataforma, atributos coletados e custo operacional |
| Cloud Logging | Consulta de registros existentes e investigação pontual | Usar logs sanitizados, retenção e permissões mínimas |
| Cloud Monitoring | Métricas, alertas e visualização de infraestrutura | Avaliar cobertura e custo de métricas, políticas e notificações |
| Google Play Console / Android vitals | Visão complementar de falhas e ANRs por release distribuída | Confirmar dados disponíveis e limitações de cobertura |
| Cloud Billing | Visibilidade de consumo e orçamento | Aprovar valores, alertas e responsáveis antes de configuração |
| Painel administrativo Store&Connect | Consolidar indicadores e triagem | Construir apenas se os consoles existentes não atenderem à necessidade |

A documentação oficial informa suporte do plugin Flutter `firebase_crashlytics` para Android e plataformas Apple; existe também documentação específica para Crashlytics Web. Isso não comprova compatibilidade direta do plugin Flutter com a Web do Store&Connect. Avaliar separadamente a integração Web, seus requisitos, maturidade e compatibilidade. Não assumir que uma configuração Android cobre Web.

Nenhuma ferramenta foi instalada, habilitada ou contratada por este documento. Versões, SDKs e preços deverão ser reconfirmados na implementação.

## 7. Modelo mínimo de telemetria (proposta, não contrato implementado)

Preferir indicadores agregados e categorias de baixa cardinalidade. Quando uma ocorrência individual for necessária, usar esquema pequeno, versionado e validado.

| Campo candidato | Uso |
|---|---|
| schemaVersion | Evolução do formato |
| occurredAt | Horário UTC do evento |
| environment / platform / appVersion | Separação HML/PROD e regressões |
| operation / stage / outcome | Operação, etapa e resultado enumerados |
| durationMs | Duração da etapa quando mensurável |
| errorCategory | Categoria sanitizada, sem mensagem bruta arbitrária |
| itemCountBucket / idleTimeBucket | Contexto agregado da venda, quando necessário |
| correlationId | Identificador técnico aleatório de curta duração, somente se necessário para investigação |

Identificadores técnicos de alta cardinalidade não devem ser labels de métricas nem atributos de Performance Monitoring. Não enviar IDs de usuários ou lojas, nomes ou identificadores comerciais a serviços de diagnóstico sem análise específica de necessidade, privacidade e política do fornecedor. Se identificação de loja for indispensável ao tratamento de incidentes, avaliar associação interna de acesso restrito e minimizada, separada da telemetria agregada; não criar essa associação automaticamente.

Não capturar payloads de transações, corpos de webhook, CPF/CNPJ, contatos, endereços, dados de cartão, tokens, credenciais, conteúdo de cupom/NFC-e, preços, custos, estoque detalhado ou dados de clientes. Sanitizar URLs, parâmetros, stack traces e exceções antes do envio quando necessário. Revisar também atributos coletados automaticamente por SDKs.

## 8. Central administrativa — visão desejada

Painel exclusivo de administração técnica, separado das telas comerciais do lojista. Reutilizar o mecanismo de autenticação/autorização administrativa existente, se comprovadamente adequado; não ampliar perfis de lojas.

- Visão geral: saúde dos serviços, volume observado, falhas críticas, duração p50/p95, pendências e custo estimado.
- Filtros: ambiente, período, plataforma, versão e operação. Mostrar horário da última atualização e origem do indicador.
- Incidentes: gravidade, primeira/última ocorrência, recorrência, impacto, versão e estado da investigação. Separar incidentes novos de conhecidos.
- Comparação de releases: identificar regressões sem confundir diferença de volume ou perfil de uso com piora real.
- Histórico: correção associada, teste HML, autorização de publicação, versão corrigida e verificação posterior.

Não prometer tempo real: dados podem ser amostrados, atrasados ou indisponíveis. A central deve indicar essas condições. A disponibilidade não pode ser calculada somente a partir de ausência de erros em vendas observadas.

## 9. Alertas e resposta a incidentes

Definir regras de alerta após coletar uma linha de base representativa, com volume mínimo, janela de avaliação, deduplicação, recuperação e limite de notificações. Os critérios abaixo são propostas para homologação, não limites ativos nem SLA contratado.

| Gravidade | Exemplo | Ação esperada |
|---|---|---|
| P1 — Crítica | Evidência de perda de operação, risco de duplicidade, indisponibilidade comercial ampla ou falha de segurança | Notificar responsável técnico imediatamente; preservar evidências; nenhuma correção automática |
| P2 — Alta | Aumento sustentado de falhas, travamentos ou pendências; degradação relevante de uma versão | Investigar impacto, comparar referência PROD e preparar correção HML |
| P3 — Observação | Lentidão recorrente da primeira venda, p95 em elevação, falhas pontuais recuperáveis | Acompanhar tendência e priorizar conforme frequência e impacto |
| P4 — Informativa | Alterações normais de uso e consumo | Consolidar no relatório periódico |

Para latência, um exemplo futuro de regra P2 seria p95 acima do limite aprovado durante janelas consecutivas e com amostras suficientes; não definir valor numérico antes da linha de base. Para pendências, distinguir idade e estado comercial de ausência de conectividade esperada. Erros legítimos de validação, cancelamentos e recusas de segurança não devem virar indiscriminadamente incidentes críticos.

Canal inicial sugerido: e-mail administrativo, com resumo periódico para itens não críticos. Avaliar outros canais apenas se necessário. Notificações não devem incluir dados privados, segredos ou links com tokens. Alertas podem ser enviados automaticamente após configuração autorizada; alterações comerciais ou de infraestrutura jamais serão acionadas automaticamente.

Fluxo: detectar → correlacionar → classificar → preservar evidência → consultar PROD → comparar HML → corrigir diferença mínima em HML → homologar → obter autorização de promoção → acompanhar versão → confirmar recuperação → registrar encerramento.

## 10. Privacidade, segurança e custos

- Avaliar a coleta sob a LGPD, finalidade, necessidade, base legal aplicável, transparência, acesso, retenção e descarte. A política de privacidade e declarações da Google Play devem refletir o tratamento efetivo; avaliar antes de ativar novos SDKs.
- Isolar projetos `store-connect-hml` e `store-connect-app`. Não transportar dados, logs privados ou credenciais de PROD para HML.
- Usar privilégios mínimos e acesso administrativo auditável; segredos somente nos mecanismos protegidos existentes. Não expor consoles ou logs brutos a lojistas.
- Definir amostragem para eventos de rotina, preservar evidências de falhas relevantes dentro dos limites aprovados, limitar volume e taxa de envio, evitar duplicações e rótulos de alta cardinalidade.
- Avaliar retenção mínima necessária e excluir dados desnecessários conforme política aprovada. Nenhum período de retenção fica autorizado por este documento.
- Usar mecanismos existentes de coleta/armazenamento sempre que possível; não criar documento Firestore para cada evento por padrão, nem polling contínuo ou funções de aquecimento.
- Avaliar custos de ingestão, armazenamento/retenção, métricas, consultas, alertas, tráfego e infraestrutura. Não presumir que o plano Blaze garanta custo zero.
- Antes da ativação, apresentar estimativa mensal incremental em cenários de poucas, médias e muitas lojas, com premissas de eventos por loja/dia, tamanho médio e amostragem. Solicitar aprovação de orçamento, alertas e limites de coleta. Alertas de orçamento não equivalem a bloqueio automático de gastos.
- A telemetria deve degradar de forma segura sob indisponibilidade: não bloquear checkout, não ocupar indefinidamente armazenamento e não competir com filas comerciais duráveis. Descartar diagnósticos de rotina conforme política, nunca vendas.

## 11. Plano de implantação futura — proposta de etapas

**Etapa O1 — inventário e linha de base:** verificar somente recursos já existentes e evidências disponíveis, inicialmente sem mudanças; identificar lacunas, cobertura, custos e indicadores prioritários. Não recuperar operações pendentes para produzir métricas.

**Etapa O2 — monitoramento mínimo:** testar em HML coleta de falhas, tempos do checkout e indicadores do backend, reaproveitando ferramentas existentes. Validar ausência de dados privados e impacto no desempenho. Começar pelo fluxo de venda, sem instrumentar todo o sistema.

**Etapa O3 — alertas e piloto:** definir limiares a partir da linha de base, validar notificações com eventos sintéticos HML, estimar custos e solicitar autorização para piloto controlado em PROD. Estabelecer responsável e processo de triagem.

**Etapa O4 — painel administrativo:** criar uma visão consolidada somente quando demonstrada sua necessidade. Reutilizar indicadores e fontes existentes; não replicar bancos comerciais para diagnóstico.

**Etapa O5 — expansão:** adicionar produtos/variantes, sincronização, Asaas, fiscal e integrações futuras conforme disponibilidade, prioridade e evidências. Comparar releases e ajustar regras para reduzir alertas inúteis.

Cada etapa requer autorização própria de implementação e publicação. Não iniciar nenhuma delas enquanto a prioridade do proprietário permanecer em outras entregas.

## 12. Critérios de homologação e aceite

- Eventos sintéticos HML geram indicadores e alertas esperados, sem acessar dados reais de PROD.
- Ocorrências são corretamente classificadas; falhas simuladas, cancelamentos e vendas pendentes não aparecem como vendas confirmadas.
- Duração medida corresponde aos marcos definidos; amostras pequenas, atraso e ausência de dados são claramente sinalizados.
- Falha de telemetria, falta de rede, encerramento do aplicativo e troca de sessão não bloqueiam ou alteram os contratos comerciais.
- Verificar ausência de segredos e dados privados em eventos, atributos, registros, notificações e painel; validar controle de acesso e separação HML/PROD.
- Demonstrar custo incremental estimado e impacto de desempenho aceitável segundo limites aprovados pelo proprietário.
- Confirmar deduplicação de alertas, recuperação, ausência de ações automáticas sobre dados comerciais e procedimento de investigação reproduzível.
- Homologar Android e Web separadamente, respeitando a matriz de promoção, versões e cobertura efetiva. Não declarar que todas as falhas são capturadas.
- Registrar fontes, configurações, limites, testes e evidências no GitHub apenas após autorização. Não incluir logs privados, credenciais, bancos ou binários.

## 13. Decisão atual e governança documental

Latência da primeira venda: **em observação; sem intervenção nesta etapa**. Não existe monitoramento automático ativo comprovado por este documento. Não há fornecedor adicional contratado, arquitetura final, orçamento aprovado ou SLA definido.

Caminho sugerido no repositório:

`docs/planejamento/OBSERVABILIDADE_E_MONITORAMENTO_PROATIVO.md`

Referenciar a proposta em `docs/codex/CURRENT_WORK.md`, na área de futuras entregas. Verificar se já existe documento equivalente antes de criar outro. Registrar também a decisão de observar a latência na documentação da F12-A.1, sem reabrir sua investigação agora.

Preservar o índice Git original, os quatro documentos staged e trabalhos independentes. Incluir seletivamente esta documentação na próxima consolidação expressamente autorizada. Não executar commit, push, build, deploy, alteração Firebase ou acesso a dispositivos somente por este registro.

## 14. Referências técnicas oficiais consultadas em 07/12/2026

- Firebase Crashlytics para Flutter: https://firebase.google.com/docs/crashlytics/flutter/get-started
- Compatibilidade e FAQ do Crashlytics: https://firebase.google.com/docs/crashlytics/troubleshooting
- Crashlytics Web (integração a avaliar separadamente): https://firebase.google.com/docs/crashlytics/web/get-started
- Performance Monitoring para Flutter: https://firebase.google.com/docs/perf-mon/flutter/get-started
- Traces personalizados e cuidados com atributos: https://firebase.google.com/docs/perf-mon/custom-code-traces
- Performance Monitoring Web: https://firebase.google.com/docs/perf-mon/get-started-web
- Cloud Logging e alertas: https://docs.cloud.google.com/logging/docs/alerting/monitoring-logs
- Preços de Google Cloud Observability: https://cloud.google.com/products/observability/pricing

Estas referências fundamentam a avaliação futura dos recursos; não comprovam que estejam ativos no Store&Connect. Confirmar documentação, compatibilidade, preços e políticas vigentes antes de implementar.
