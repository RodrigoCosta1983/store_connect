# STORE&CONNECT — GESTÃO E FECHAMENTO DE CAIXA

**Data:** 10/12/2026  
**Versão documental:** 1.1  
**Status:** Planejada — desenvolvimento não iniciado.  
**Prioridade:** Próxima entrega após a conclusão integral da F12 (A, B e C).  
**Identificação sugerida:** F15 — numeração provisória, a confirmar no planejamento oficial.  
**Escopo atual:** Exclusivamente documentação e planejamento; não autoriza implementação, publicação ou alteração de ambientes.

## 1. Objetivo

Evoluir o módulo de Caixa — movimentações do Store&Connect para oferecer ao lojista uma visão consolidada das vendas, entradas, saídas e recebimentos de cada dia, com subtotais, totais, histórico diário e fechamento manual opcional.

A funcionalidade deve atender tanto ao estabelecimento que faz conferência rigorosa de caixa quanto ao que apenas deseja acompanhar o movimento financeiro do dia. Não exigir abertura ou fechamento de caixa para vender.

## 2. Referência atual e regras aprovadas

A tela apresentada pelo proprietário em 10/12/2026 contém lançamento manual com tipo, valor, categoria, motivo e data; lista de lançamentos anteriores; e a informação de que recebimentos de fiado são registrados automaticamente pela conta do cliente. As capturas também evidenciam valores sem formatação monetária completa, mensagens de confirmação com estados e identificadores técnicos e um código exibido ao lado da categoria. A origem desse último código ainda não foi verificada; pode corresponder ao operador, mas não deve ser presumida.

Decisões expressas do proprietário:

- Exibir subtotais, totais e resumo financeiro diário.
- Permitir fechamento manual, sem torná-lo obrigatório.
- Encerrar automaticamente o período diário na virada do dia, preservando-o como histórico quando não houver fechamento manual.
- Organizar a entrega para depois da conclusão da F12.
- Substituir mensagens e códigos técnicos da interface do caixa por informações claras para o lojista, preservando os registros internos.

As demais regras deste documento são propostas funcionais e técnicas para validação antes da implementação. Os contratos, campos, permissões e mecanismos efetivamente existentes em PROD ainda deverão ser conferidos no início da etapa.

## 3. Experiência do lojista

Manter a tela atual e os lançamentos manuais. Acrescentar um resumo do dia, preferencialmente no topo da tela ou em uma área acessível diretamente, sem prejudicar a rapidez do lançamento.

### 3.1 Resumo diário

Exibir a data selecionada, o estado da conferência e os seguintes grupos:

- Vendas: subtotal por forma de pagamento (dinheiro, Pix, débito, crédito, fiado e outras formas já suportadas) e total de vendas confirmadas.
- Recebimentos de contas de clientes: subtotal por forma de pagamento, quando registrada, separado das vendas do dia.
- Movimentações manuais: entradas e saídas, com subtotais e categorias.
- Dinheiro físico: saldo inicial/troco, quando conhecido; entradas e saídas em dinheiro; movimento líquido e saldo esperado, quando calculável.
- Ações: consultar histórico, conferir/fechar caixa e consultar detalhes dos valores.

Usar os meios de pagamento e categorias canônicos já existentes. Não introduzir novas categorias obrigatórias nem exigir preenchimento adicional no checkout sem necessidade comprovada e aprovação.

### 3.2 Exemplo ilustrativo de resumo

Valores fictícios, exclusivamente para demonstrar a apresentação e a matemática.

| Vendas confirmadas | Valor |
|---|---:|
| Dinheiro | R$ 650,00 |
| Pix | R$ 480,00 |
| Débito | R$ 320,00 |
| Crédito | R$ 570,00 |
| Fiado | R$ 180,00 |
| **Total de vendas** | **R$ 2.200,00** |

| Movimento do dinheiro físico | Valor |
|---|---:|
| Saldo inicial/troco informado | R$ 150,00 |
| Vendas em dinheiro | R$ 650,00 |
| Recebimentos de fiado em dinheiro | R$ 160,00 |
| Outras entradas em dinheiro | R$ 40,00 |
| **Subtotal de entradas do período (sem saldo inicial)** | **R$ 850,00** |
| Saídas em dinheiro | − R$ 120,00 |
| **Movimento líquido do dia** | **R$ 730,00** |
| **Saldo esperado em dinheiro** | **R$ 880,00** |

O troco inicial de R$ 150,00 é contado uma única vez. Se já estiver registrado como uma entrada manual, não somá-lo novamente como saldo inicial. O total de vendas de R$ 2.200,00 não representa dinheiro físico disponível nem lucro. O recebimento de uma dívida anterior não constitui uma nova venda.

### 3.3 Mensagens de movimentação e histórico — revisão de 10/12/2026

Evidências observadas nas novas capturas do Android PROD: uma saída de R$ 15,00, motivo Almoço, categoria Outros, apresenta ora “Resultado original: confirmed — [identificador]”, ora “Movimentação confirmada: manual-cash-v1-[identificador]”. O histórico mostra um código iniciado por Hs4419j ao lado de Outros e valores como R$ 15, R$ 150, R$ 80.7 e R$ 79.7. As imagens não demonstram a origem do código, a existência de duplicidade nem o contrato de cada resposta; verificar somente o componente afetado em PROD antes de implementar em HML.

**Requisito:** apresentar o significado comercial do resultado, não a representação técnica. Preservar os estados, identificadores de operação, autoria, trilha de auditoria, idempotência e proteções existentes. Não modificar o backend apenas para trocar textos de interface.

| Situação comprovada pelo contrato vigente | Mensagem proposta |
|---|---|
| Nova movimentação confirmada | Movimentação registrada com sucesso! |
| Consulta ou repetição idempotente retorna confirmação de operação anterior | Esta movimentação já foi registrada com sucesso. |
| Operação pendente de confirmação | Movimentação aguardando confirmação. |
| Resultado desconhecido ou não verificável | Não foi possível confirmar o resultado. Consulte a situação da movimentação antes de registrar novamente. |
| Operação rejeitada de forma definitiva | Movimentação não registrada. Exibir o motivo compreensível quando disponível. |
| Confirmação existente, mas atualização do histórico ainda pendente, se prevista pelo contrato | Movimentação confirmada. O histórico ainda está sendo atualizado. |

Os textos são propostas condicionadas à semântica efetivamente comprovada. Não interpretar todo erro de comunicação como rejeição nem todo retorno original como uma nova movimentação. Não incentivar reenvio de operação incerta; reutilizar a consulta segura existente, se disponível, mantendo os bloqueios atuais. Não ocultar pendências nem exibir sucesso antes da confirmação. Não acrescentar sincronização, reenvio ou recuperação automática.

Após confirmação, exibir tipo, valor formatado, motivo, categoria e data, mantendo a ação “Nova movimentação” conforme o fluxo existente. Exemplo: “Movimentação registrada com sucesso! — Saída de R$ 15,00 — Almoço”. Não reabilitar a edição de uma operação já confirmada nem criar outro lançamento automaticamente.

No histórico, apresentar motivo, tipo, valor, categoria, data e operador quando disponível. Diferenciar entradas e saídas por texto e sinal, não apenas por cor. Exemplo: “Almoço · Saída · Outros · − R$ 15,00”. Identificadores internos não devem aparecer na interface comercial normal. Preservá-los nos registros e mecanismos técnicos autorizados já existentes.

Verificar especificamente o campo exibido ao lado da categoria (código Hs4419j...). Se for identificador de operador, reutilizar a fonte de nomes e vínculos autorizados da própria loja; não inventar nomes, atribuir autoria histórica ao usuário atual, criar novos perfis ou ampliar permissões. Quando não houver nome comprovado, exibir “Operador não identificado” (ou “Nome do operador indisponível”, quando houver vínculo conhecido sem nome). Se o código tiver outra finalidade, apresentar o rótulo comercial apropriado ou omiti-lo da interface normal, sem alterar seu valor interno. Evitar consultas repetidas por item e custos adicionais desnecessários.

Padronizar a moeda em toda a tela de caixa, inclusive histórico e confirmação, com o formatador BRL canônico: R$ 15,00; R$ 150,00; R$ 80,70; R$ 79,70. Preservar valores armazenados e precisão monetária. Reutilizar o padrão de mensagens amigáveis já existente no Store&Connect quando aplicável.

## 4. Virada automática do dia

Cada loja deve possuir um período diário identificado pela data comercial e pelo fuso horário aplicável. A proposta inicial é utilizar America/Sao_Paulo para as lojas brasileiras, respeitando eventual configuração canônica já existente.

- O período começa às 00:00 e termina imediatamente antes das 00:00 do dia seguinte, no fuso da loja. Usar intervalos de início inclusivo e fim exclusivo.
- À virada do dia, o resumo anterior torna-se histórico e o novo período passa a ser exibido automaticamente.
- O histórico deve estar disponível mesmo se o aplicativo estava fechado, o dispositivo estava desligado ou não houve conferência manual.
- A virada não cancela, altera, exclui ou duplica vendas, movimentações, contas a receber ou registros de estoque.
- O novo período começa com seus próprios movimentos. Isso não significa que o dinheiro físico existente tenha sido retirado, zerado ou conferido.
- Não gerar sangrias, suprimentos, lançamentos artificiais, baixas de estoque ou transferências financeiras pela simples mudança de data.
- Não transportar saldo presumido automaticamente para o dia seguinte. A regra de continuidade de numerário, se necessária, deverá ser validada com o proprietário e com o modelo atual de PROD. Sem saldo inicial confiável, exibir o movimento líquido e sinalizar que o saldo físico esperado não está determinado.

### 4.1 Estados apresentados ao usuário

| Estado | Significado |
|---|---|
| Em andamento | Dia atual, ainda sem conferência manual. |
| Conferido manualmente | Houve conferência registrada pelo operador; informar data e hora. |
| Encerrado automaticamente — sem conferência | Dia anterior sem fechamento manual; histórico calculado a partir dos registros disponíveis. |
| Movimentos após conferência / atualização pendente | Indicação complementar quando há registros posteriores, sincronização tardia ou dados ainda incompletos. |

Os nomes acima são rótulos propostos, não novos campos ou enums já definidos. O encerramento automático é temporal e não equivale a uma conferência de dinheiro físico.

### 4.2 Implementação preferencial, sujeita à verificação de PROD

Preferir o encerramento lógico pela data comercial: determinar se o dia já terminou ao consultar ou atualizar o resumo. Assim, não é necessário executar um job por loja à meia-noite apenas para marcar um dia como histórico.

O aplicativo aberto durante a virada deve atualizar a data; ao reabrir ou retornar do segundo plano, deve reconhecer o período correto. O histórico deve ser recuperável sem depender de uma execução anterior do aplicativo.

Não criar Cloud Scheduler, Functions agendadas, minInstances, serviços adicionais ou rotinas de gravação em massa sem demonstrar necessidade técnica, avaliar custos e obter autorização específica. A estratégia de consultas, índices e eventual consolidação persistida será definida somente após verificar o volume e os contratos existentes.

## 5. Fechamento manual opcional

O operador autorizado pode conferir o caixa a qualquer momento:

1. Abrir o resumo da data.
2. Selecionar Conferir/Fechar caixa.
3. Consultar os valores calculados pelo sistema e o saldo esperado, se conhecido.
4. Informar o valor efetivamente contado em dinheiro.
5. Visualizar a diferença (valor contado menos saldo esperado), indicando sobra, falta ou conferência exata. Se o saldo esperado não for conhecido, não inventar diferença.
6. Informar observação, especialmente quando houver divergência.
7. Confirmar explicitamente o registro da conferência.

Exemplo: saldo esperado R$ 880,00; dinheiro contado R$ 875,00; diferença − R$ 5,00 (falta).

Registrar a loja, data comercial, horário, operador, valores de referência e contado, diferença quando calculável e observação, reutilizando os mecanismos existentes de identidade, autorização e auditoria. O formato persistido definitivo será definido após inspeção de PROD.

O fechamento não bloqueia novas vendas, recebimentos ou lançamentos permitidos. Não altera automaticamente saldo, estoque ou contas a receber e não gera ajuste financeiro para forçar a diferença a zero.

Se houver movimentos posteriores ou sincronização tardia, preservar a conferência original e sinalizar a divergência entre aquele registro e o resumo atualizado. Permitir nova conferência autorizada, sem sobrescrever silenciosamente a anterior. Evitar duplicidade por clique repetido, falha de rede ou uso concorrente de dispositivos.

## 6. Histórico diário e relatórios

Permitir consultar qualquer data anterior dentro do histórico disponível, inclusive dias sem fechamento manual. Exibir o resumo, subtotais, totais, movimentos detalhados e o estado da conferência. Um dia sem movimentos confirmados pode ser exibido com totais zerados quando a consulta estiver completa; ausência de dados por erro ou sincronização não deve ser apresentada como zero confirmado.

Filtros propostos: data/período, tipo (entrada/saída), categoria e, quando disponível, forma de pagamento. A consulta não modifica os registros de origem.

Como complemento, oferecer relatório PDF do resumo diário e da conferência, reutilizando a infraestrutura de relatórios existente quando aplicável. O relatório deve indicar data, loja, valores, situação da conferência e eventuais pendências, sem se apresentar como documento fiscal. A exportação não é condição para a entrega do resumo diário.

## 7. Regras financeiras e integridade

- Separar venda realizada, recebimento efetivo, movimento manual e saldo físico. Não confundir faturamento com fluxo de caixa ou lucro.
- Em pagamentos divididos, contabilizar cada parcela no meio correto; a soma das parcelas deve reconciliar com o valor da venda segundo o contrato vigente. Não somar o total da venda novamente aos subtotais.
- Venda a fiado integra o total de vendas, mas não representa entrada imediata de dinheiro. Seu recebimento posterior integra o movimento financeiro na data apropriada, sem criar outra venda.
- Recebimentos de fiado já registrados automaticamente não devem ser duplicados no resumo nem exigir novo lançamento manual.
- Pix e cartão não compõem o saldo de dinheiro físico. Não inferir liquidação bancária, taxas ou valores recebidos quando não registrados.
- Movimentos sem forma de pagamento conhecida não devem ser classificados automaticamente como dinheiro físico, salvo quando o contrato canônico comprovar essa natureza. Exibir valores não classificados separadamente.
- Reutilizar as regras existentes de cancelamento, estorno, devolução e correção, quando suportadas. Não implementar um novo módulo de devoluções nesta fase. Explicitar a base dos totais e reconciliar valores sem duplicação.
- Usar a data comercial e as fontes de verdade já adotadas por PROD, distinguindo data do evento, data informada e horário de confirmação/sincronização. Definir a atribuição de movimentos tardios conforme os contratos vigentes, sem alterar datas históricas para facilitar o cálculo.
- Operações pendentes, desconhecidas, rejeitadas ou com confirmação incompleta não devem ser apresentadas como valores confirmados. Informar a existência de pendências quando a informação estiver disponível; não reenviar, recuperar ou limpar operações como parte do caixa.
- Efetuar cálculos monetários em centavos ou no mecanismo de precisão monetária canônico existente. Formatar todos os valores em pt-BR, com duas casas decimais.
- Manter registros históricos e autoria. Exibir o nome do operador quando houver vínculo autorizado; caso contrário, apresentar identificação amigável, sem inventar autoria para registros legados.
- Respeitar isolamento por loja e permissões vigentes. Não ampliar acesso financeiro ou expor dados de outras lojas.

## 8. Organização proposta da entrega

### Etapa A — Resumo diário e histórico

- Conferir exclusivamente o componente de caixa e suas fontes financeiras na versão efetivamente publicada em PROD.
- Comparar com HML e reutilizar os contratos existentes, adaptando apenas as diferenças necessárias de ambiente.
- Implementar resumo, subtotais, totais, histórico e virada lógica do dia em HML.
- Melhorar formatação monetária, identificação do operador e apresentação de entradas/saídas.
- Implementar as mensagens comerciais e a apresentação do histórico da seção 3.3, preservando os contratos de confirmação e idempotência.

### Etapa B — Conferência e fechamento manual

- Implementar o fluxo opcional de contagem, diferença, confirmação e histórico de conferências.
- Preservar a conferência anterior e sinalizar movimentos posteriores ou pendentes.
- Garantir continuidade das vendas independentemente do estado do caixa.

### Etapa C — Relatórios e acabamento

- Acrescentar filtros e relatório PDF, reutilizando os recursos existentes.
- Validar usabilidade Android e Web conforme as plataformas atendidas pelo módulo atual.
- Consolidar documentação, testes e evidências; preparar promoção controlada somente após autorização.

As etapas são divisões funcionais sugeridas, não autorizações separadas de execução. Podem ser implementadas em um único ciclo HML quando o escopo e a segurança estiverem claros, evitando fragmentação desnecessária.

## 9. Critérios mínimos de aceitação em HML

| ID | Cenário | Resultado esperado |
|---|---|---|
| CX01 | Loja sem abertura ou fechamento manual | Vendas e lançamentos continuam funcionando. |
| CX02 | Vendas por meios distintos e pagamento dividido | Subtotais reconciliam com o total sem duplicidade. |
| CX03 | Venda a fiado e recebimento posterior | Venda e recebimento aparecem nas respectivas datas e grupos; sem duplicidade. |
| CX04 | Entradas, saídas e troco | Movimento líquido e saldo esperado corretos; troco contado uma vez. |
| CX05 | Saldo inicial ou meio de pagamento desconhecido | Não inventa saldo físico nem classificação; sinaliza dados insuficientes. |
| CX06 | Virada de 23:59 para 00:00 | Dia anterior vira histórico; novo dia não inclui os movimentos anteriores. |
| CX07 | Aplicativo fechado durante a virada | Ao retornar, exibe o novo dia e permite consultar o anterior sem fechamento manual. |
| CX08 | Conferência com valor exato, sobra e falta | Diferenças corretas; nenhuma movimentação financeira artificial. |
| CX09 | Venda após conferência manual | Venda permitida; conferência original preservada; resumo atualizado e sinalizado. |
| CX10 | Sincronização tardia ou operação de resultado desconhecido | Histórico atualizado conforme contrato; pendências não tratadas como confirmadas; nenhuma recuperação automática. |
| CX11 | Repetição da confirmação e concorrência | Sem registros duplicados ou perda de conferências. |
| CX12 | Consulta histórica, dia sem movimento e erro de leitura | Distingue zero confirmado de dados indisponíveis; não modifica histórico. |
| CX13 | Usuários/lojas distintos e permissões | Isolamento e autorização mantidos. |
| CX14 | Formatação, filtros e PDF (quando entregue) | Valores BRL corretos; relatório coerente com o resumo e situação da conferência. |
| CX15 | Regressão de checkout, estoque e contas a receber | Comportamento existente preservado, incluindo pagamento dividido e variantes. |
| CX16 | Nova confirmação e retorno de confirmação anterior | Mensagens comerciais distintas conforme o contrato; sem códigos técnicos na tela e sem lançamento duplicado. |
| CX17 | Pendente, desconhecido, rejeitado e histórico ainda não atualizado (quando aplicável) | Mensagem fiel ao estado real; nenhuma confirmação falsa, reenvio automático ou perda da operação. |
| CX18 | Operador com nome autorizado, sem nome ou registro legado | Nome correto quando disponível; alternativa amigável quando ausente; sem inventar autoria, expor identificador bruto ou ampliar permissões. |
| CX19 | Apresentação de valores e histórico | Entradas e saídas identificáveis por texto e sinal, moeda pt-BR com duas casas, motivo/categoria/data coerentes; registros internos preservados. |

Executar testes proporcionais ao escopo, com dados sintéticos de HML e validação manual. Não alterar asserções apenas para obter aprovação. Não usar vendas protegidas ou dados comerciais de PROD como massa de teste.

## 10. Governança e início autorizado

**PROD é a referência. HML é o ambiente de desenvolvimento e homologação.**

- Não iniciar esta funcionalidade antes de concluir a F12 e obter autorização para a nova etapa.
- Ler AGENTS.md, docs/codex/CURRENT_WORK.md e esta especificação; verificar o estado real do Git e a documentação vigente.
- Verificar somente o componente afetado em PROD, em modo de leitura e dentro do escopo autorizado; comparar HML e implementar a menor extensão necessária.
- Manter Firebase, dados, credenciais e infraestrutura de HML isolados de PROD.
- Preservar todas as vendas pendentes/desconhecidas, filas locais, dados comerciais e as duas tentativas protegidas no Samsung. Não recuperar, reenviar, excluir ou modificar esses registros.
- Não modificar PROD, permissões, regras de segurança, infraestrutura ou dependências sem autorização aplicável. Interromper diante de erro ou resultado incerto, sem repetição automática.
- Não iniciar auditoria ampla, refatoração geral, nova arquitetura financeira ou investigação da latência da primeira venda como parte desta entrega.
- Validar em HML, registrar evidências e encerrar a etapa antes de promover a PROD mediante autorização expressa.

## 11. Registro no planejamento do repositório

Caminho sugerido para este documento: `docs/planejamento/GESTAO_E_FECHAMENTO_DE_CAIXA.md`.

Na próxima consolidação documental autorizada, acrescentar ao início de `docs/codex/CURRENT_WORK.md`, preservando todos os registros existentes:

> **Planejamento futuro — Gestão e Fechamento de Caixa — 10/12/2026**
>
> Funcionalidade planejada, desenvolvimento não iniciado. Prioridade definida pelo proprietário: após a conclusão integral da F12-A/B/C. Identificação F15 sugerida, numeração definitiva a confirmar. Referência: [GESTAO_E_FECHAMENTO_DE_CAIXA.md](../planejamento/GESTAO_E_FECHAMENTO_DE_CAIXA.md).
>
> Resumo diário com subtotais por forma de pagamento, entradas, saídas, recebimentos e saldo em dinheiro quando calculável; fechamento manual opcional; encerramento automático do período à meia-noite, com histórico sem conferência quando aplicável. Nenhuma abertura ou conferência obrigatória para vender. Mensagens comerciais claras, histórico legível, moeda BRL padronizada e identificação amigável do operador, sem expor códigos internos nem alterar as proteções. Reutilizar PROD como referência e desenvolver em HML. Autorização exclusivamente documental; sem implementação, build, deploy, commit ou push nesta etapa.

## 12. Pontos a confirmar antes da implementação

- Numeração definitiva e branch da nova etapa, conforme o planejamento vigente.
- Fontes canônicas de vendas, recebimentos, movimentações, datas e meios de pagamento; regras de estorno e lançamentos retroativos existentes em PROD.
- Forma atual de registrar troco inicial e eventual continuidade do numerário entre dias, sem duplicação.
- Permissões de consulta/conferência, tratamento de movimentos tardios e estratégia de leitura/consolidação com custo proporcional.
- Origem do código ao lado da categoria, fonte autorizada do nome do operador e semântica dos resultados de confirmação, consulta e atualização do histórico em PROD.

Esses pontos não impedem a aprovação documental da ideia. Devem ser resolvidos de forma direcionada quando a nova etapa for autorizada, sem interromper a F12.

**Princípio final:** o caixa é uma ferramenta de acompanhamento e conferência, não uma barreira à operação da loja.
