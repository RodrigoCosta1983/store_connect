# Store&Connect — F11: etiquetagem e identificação de produtos

Versão2.0 — estado consolidado de 06/12/2026. Desenvolvimento concluído; HML homologado pelo proprietário. Este é o registro funcional vigente; o planejamento original permanece ao final apenas como histórico.

## Funcionalidade aprovada e limites

- Etiquetas de produtos simples ou de uma variante explicitamente selecionada. Reutilizam produtos/variantes/atributos, preço vigente e leitores existentes; não criam códigos nem alteram produtos, preços, estoque, vendas ou financeiro.
- Formatos40×30,50×30,60×30 e70×30mm;50×30 mm padrão; quantidade 1–100; preço opcional; nome do estabelecimento, produto, atributos de cor/tamanho quando houver e COD legível.
- Code 128 é preferencial; Automático o utiliza quando as barreiras de legibilidade permitem e usa QR estático como alternativa. Também há escolha explícita Código de barras/QR Code. QR contém somente o COD comercial canônico, não URL, serviço externo ou identificador novo; geração local com bibliotecas existentes pdf/barcode/printing.
- Code 128 preserva módulo mínimo de dois pontos a203 dpi, zona livre de dez módulos por lado e altura 8 mm. QR usa correção M, quatro módulos de zona livre e mínimo de três pontos a203 dpi. Layout ampliado aproveita a área disponível com módulos inteiros, mantendo texto e quiet zone. COD longo/inválido ou formato insuficiente bloqueia saída, sem modificar o cadastro.
- Prévia, exportação PDF e impressão compartilham o documento congelado; validações de sessão/escopo/cadastro/preço antes da saída mantidas. Respeitar dimensões físicas e escala 100%; capacidade imprimível/driver/protocolo da impressora são específicos. Nenhuma compatibilidade térmica direta foi presumida.
- Pesquisa em Nova Venda por nome ou COD de simples, nome do pai e COD específico de variante. Zeros à esquerda/normalização preservados; resultados identificados e seleção manual. Duplicidades não são resolvidas pela primeira correspondência. Cache, falha, gravação pendente e cobertura incompleta são sinalizados como parciais.
- Primeira pesquisa de variantes abre leitores por pai ativo. O custo inicial é proporcional aos registros retornados (e mínimos do Firestore), com possíveis leituras em atualização/reconexão. Digitar não dispara uma consulta remota por tecla nem varredura repetida do catálogo.
- Câmera Android usa Google Code Scanner 16.1.0 para Code 128/QR, recebe somente texto e preenche o campo existente. Não envia imagens pelo código do app, não cadastra produto nem adiciona ao carrinho. Trata cancelamento, inválidos, concorrência e mudança de usuário/loja/pesquisa; depende de Google Play Services/módulo disponível. Não confundir COD com barcode de fabricante.
- A seleção e finalização continuam no fluxo comercial existente: preço/estoque e autorização são revalidados pelos contratos F10. Nenhuma nova Cloud Function, coleção, gate remoto, Rules ou admissão foi necessária à solução simplificada.

## Disponibilidade e referências

PROD nominal: CONECT_FARMA MKbZSI6ncHYZAEmFvCv9 e AMINAH yeq1EoG6PNUseAEojwa8, combinados com projeto Firebase/plataforma/contexto autenticado. HML preservado; demais lojas seguem comportamento anterior. Etiquetagem PROD é Web; câmera é Android. A raiz versionada é Android PROD 54 e os overlays por ambiente/plataforma preservam as composições reais.
Principais arquivos: product_label_{data,document,access,availability}.dart, product_label_dialog.dart, sale_product_search.dart, sale_variant_search_reader.dart, product_code_scanner.dart, product_code_scan_button.dart e ProductCodeScanner{Channel,Platform}.kt; integrações nas telas existentes de produtos/variantes/Nova Venda.
O resolvedor autoritativo antigo, certificação global, cutover e alteração de writers NÃO fazem parte desta funcionalidade ativa. Seus fontes/testes anteriores permanecem preservados localmente no checkout original e nos relatórios, sem exposição como componente publicado.

## Homologações e pendências

Desenvolvimento completo; manual Web HML e câmera física Android HML aprovados pelo proprietário. Web PROD publicada; AAB 54 validado e enviado manualmente à Play, em análise. Pendentes: confirmação consolidada Web PROD nas duas lojas, homologação comercial Android PROD 54, impressão física AMINAH e execução física16 KB. Validação estática16 KB aprovada. APK HML53 homologado não contém o último ajuste visual exclusivo da Web HML.
Versões, hashes, testes/evidências e procedimentos: [release oficial F11](../releases/f11/RELEASE_1_0_10_54.md). Não reinterpretar o planejamento histórico abaixo como estado de liberação ou como autorização para novas mudanças.

<details>
<summary>Planejamento de30/11/2026 — histórico preservado, não normativo para o estado atual</summary>

# Store&Connect — F11: Etiquetagem e identificação de produtos

**Versão:** 1.0 — proposta funcional e técnica para aprovação
**Data:** 30/11/2026
**Loja de referência:** AMINAH — moda feminina
**Status:** planejamento; implementação, compra de equipamento e publicação ainda não autorizadas.
**Ambiente de desenvolvimento:** HML, com PROD como referência funcional.

## 1. Objetivo e contexto

Permitir que lojas que comercializam produtos sem identificação de fabricante possam etiquetar suas mercadorias e localizar o item exato no checkout do Store&Connect, reduzindo erros de preço, seleção de variante e baixa de estoque.

A AMINAH já está cadastrando mercadorias e sua proprietária confirmou que possui tags personalizadas semelhantes ao modelo apresentado. Ela gostou da proposta visual de utilizar uma etiqueta adesiva menor sobre a tag da marca. Não será necessário criar uma nova tag gráfica se o material existente for adequado.

O F11 é uma funcionalidade do Store&Connect, não um sistema exclusivo da AMINAH. Deve ser opcional e reutilizável por outras lojas, sem alterar os códigos de barras de fabricante já utilizados, por exemplo, em farmácias.

O F11 não integra o trabalho de publicação F10, pagamento dividido e cupom Android em andamento. A implementação começa após o encerramento seguro dessas entregas ou autorização explícita de separação de escopo.

## 2. Decisões estabelecidas e questões abertas

| Item | Estado |
|---|---|
| Tag maior com marca/logo | Material já existente na AMINAH, conforme confirmação da proprietária |
| Adesivo menor | Impresso pelo Store&Connect e colado na tag pronta |
| Conteúdo | Nome, variantes quando existentes, código de barras, COD e preço |
| Acesso | Botão **Imprimir etiqueta** no produto, com seleção da variante quando necessária |
| Identificação na venda | Leitura do código, localização do produto/variante e uso do checkout existente |
| Impressora econômica | PT-260 / GS-PT260 são candidatas, não homologadas |
| Formato | 50 × 30 mm é hipótese inicial; confirmar medidas reais da tag, área útil e bobina |
| Preço opcional, quantidade e prévia | Propostas para o MVP, sujeitas à aprovação |
| Códigos existentes | Reutilizar contratos atuais de COD e barras; regras técnicas finais dependem da inspeção PROD |
| Disponibilidade por plano | A definir pelo proprietário; não modificar planos, trial ou assinaturas |
| Plataforma de impressão | Web se compatível; alternativa Android ou exportação de arquivo, respeitando as restrições F10 |

## 3. Modelo visual e requisitos físicos

### 3.1 Tag gráfica (não será impressa pelo sistema)

- Marca e/ou logo AMINAH, identidade visual própria e furo para fixação à peça.
- A loja utiliza as tags que já possui, desde que haja área livre suficiente para o adesivo.
- Confirmar com a proprietária uma foto da tag real, largura, altura, posição do logo e área livre para colagem. Medir antes de comprar bobinas em quantidade.

### 3.2 Adesivo térmico variável

Modelo conceitual, baseado na imagem apresentada à proprietária:

```text
┌────────────────────────────┐
│      BLUSA CANELADA        │
│         PRETA | M          │
│     [código de barras]     │
│           000102           │
│         R$ 79,90           │
└────────────────────────────┘
```

O código `000102` e o preço são exemplos fictícios. A imagem comercial aprovada é referência estética, não um código escaneável de teste. A tag maior não faz parte da impressão.

- Nome do produto em destaque, com regra de truncamento ou quebra sem ocultar informação essencial.
- Variantes em linha separada, na ordem canônica do produto (ex.: cor e tamanho); omitir quando simples.
- Código de barras funcional e área livre nas extremidades (quiet zones), gerados por biblioteca confiável.
- COD legível; se a codificação impressa for diferente do COD, apresentar também uma identificação digitável que o checkout aceite, sem induzir erro.
- Preço de venda vigente, em BRL; não imprimir custo. Opção de ocultar preço proposta. Se alterado após impressão, oferecer reimpressão; checkout usa preço vigente do sistema, não o valor impresso.
- Preto sobre branco, alto contraste, sem redimensionamento que deforme o código de barras.
- 50 × 30 mm (horizontal) como primeiro protótipo; 40 × 30 mm ou outro formato somente se as medidas e testes demonstrarem necessidade.
- Não assumir que a largura física da etiqueta é igual à largura imprimível. No anúncio PT-260, constam papel de aproximadamente 57 mm, largura de impressão de 48 mm, 203 dpi e diâmetro externo máximo de 40 mm. Confirmar no equipamento comprado; não tratar o anúncio como homologação.

## 4. Fluxo funcional da loja

1. Funcionária autorizada abre Gerenciar produtos e seleciona um produto cadastrado, novo ou existente.
2. Clica em **Imprimir etiqueta**. Se houver variantes, seleciona explicitamente a variante (nome, atributos, código e preço efetivo); não escolher silenciosamente o produto pai.
3. O sistema verifica se existe identificação válida e inequívoca. Se faltar, oferece a atribuição de código por ação autorizada, usando os mecanismos canônicos de cadastro/edição. Uma impressão nunca cria código por efeito implícito.
4. Abre prévia da etiqueta; a funcionária informa quantidade (padrão 1) e se deseja mostrar o preço. Confirma o formato e o destino de impressão suportado.
5. Imprime as cópias do mesmo item, sem criar novos produtos, códigos, lotes ou vendas.
6. Cola o adesivo em cada tag correspondente e prende à roupa. Para cadastro antigo, a primeira etiquetagem exige conferência física de modelo, tamanho e cor.
7. No caixa, lê o código com leitor compatível ou utiliza a digitação manual. O Store&Connect localiza exatamente um produto/variante da loja autenticada e usa o fluxo normal de adicionar ao carrinho.
8. Após a confirmação da venda pelo writer autorizado, o estoque correto é atualizado uma única vez. Impressão e leitura, por si só, não baixam estoque.

### 4.1 Interface proposta

- Gerenciar produtos / detalhes do produto: ação **Imprimir etiqueta**, respeitando permissões e elegibilidade existentes.
- Produto simples: ação no próprio item.
- Produto com variantes: seleção obrigatória da variante ou botão individual na lista, sem ambiguidade.
- Diálogo: item selecionado, atributos, identificação, preço, quantidade, opção de exibir preço, prévia e ação Imprimir. Exibir instrução de resolução quando não houver código válido ou impressora disponível.
- Reimprimir: utilizar o mesmo código, com dados vigentes. Não gerar novo código a cada impressão.
- Impressão de várias cópias de uma variante entra no MVP. Seleção de múltiplos produtos/variantes, impressão em lote e histórico de jobs são evoluções posteriores, se necessários.
- Não rotular produtos como "já etiquetados" automaticamente: enviar impressão não comprova que o adesivo foi fisicamente aplicado.

## 5. Identidade, COD e código de barras

### 5.1 Regras funcionais

- Produto simples é identificado pela sua identidade canônica existente. Produto com variantes é identificado pela variante específica, vinculada ao produto pai.
- Peças idênticas da mesma variante podem receber o mesmo código. Não criar serial individual por peça nem alterar a gestão de lotes.
- Se o item tiver código de barras válido e inequívoco que o checkout já reconheça, reutilizá-lo. Não substituir GTIN/EAN de fabricante automaticamente.
- Se existir COD válido, verificar se o contrato atual permite representá-lo e localizá-lo por leitura de barras sem colisões. Preservar zeros à esquerda e a semântica canônica do COD.
- COD e código de barras são conceitos distintos; não presumir que o COD atual é único ou que possa ser usado diretamente como barcode. Se faltar identificação adequada, propor código interno estável (Code 128 como primeira opção técnica) com formato compatível com o leitor e resolução exata no checkout. Não inventar EAN/GTIN comercial.
- O F10 admite COD e barras opcionais e histórico permanente de COD; não tornar tais campos obrigatórios globalmente. Exigir identificação válida apenas para imprimir etiqueta escaneável.
- Nenhum código novo pode conflitar, dentro da loja, com códigos ativos ou históricos cuja reutilização seja proibida pelo contrato existente. Concorrência entre dois operadores deve ser tratada pelo mecanismo transacional/idempotente canônico.
- Código não deve mudar por alteração de nome, preço, imagem ou saldo. Alterações explícitas de código obedecem ao histórico e às regras já existentes; etiqueta antiga deve resolver o mesmo item se permitido pelo contrato ou apresentar erro seguro. Nunca resolver para outra mercadoria.
- Item arquivado/inativo, código inexistente, conflito ou variante não elegível: impedir seleção automática e mostrar mensagem clara. Não buscar outra loja nem selecionar por aproximação.
- Caso a variante tenha lotes, conservar a política atual de seleção/baixa de lote e estoque; o F11 não define novo algoritmo de lote.

### 5.2 Reuso técnico obrigatório

Antes de propor campos, índices, Functions, permissões ou migrações, consultar em PROD o cadastro simples, cadastro/gestão de variantes F10, normalização COD/barcode, busca por código e seleção de item no checkout. Comparar somente componentes correspondentes em HML.

O esquema, nomes de campos, geração de código e formato definitivo devem ser documentados com evidência dessa inspeção. Se o mecanismo existente atender, reutilizá-lo integralmente. Caso falte recurso, acrescentar somente a menor extensão necessária, mantendo compatibilidade com clientes existentes. Não criar coleção paralela de produtos/códigos ou segundo writer por conveniência.

A geração/atribuição persistente de código é operação de cadastro protegida por Auth, App Check, perfil, loja, papel, admissão e elegibilidade comercial, usando os writers já autorizados. Prévia, exportação e impressão são leitura/renderização, sem mutação de estoque ou dados comerciais. Uma impressão com resultado desconhecido não deve provocar reimpressão automática.

## 6. Impressão e compatibilidade de plataformas

### 6.1 Hardware candidato (não comprado/homologado neste documento)

| Equipamento | Uso / condição |
|---|---|
| MDK-082 atual | Continuar para cupom de venda; não presumir suporte a adesivos GAP |
| PT-260 da Shopee | Candidata de baixo custo; anúncio informa TSPL, GAP, Bluetooth, USB, 50 × 30 mm |
| Goldensky GS-PT260 | Alternativa; limitação de etiquetagem em PC relatada na pesquisa anterior; confirmar modelo e documentação |
| Bobina | Térmica direta adesiva segmentada, sem ribbon, largura/diâmetro e GAP compatíveis com a unidade real |

Meta econômica informada: impressora até cerca de R$ 150. Não há compra autorizada, cotação vinculante ou confirmação de estoque. Antes de adquirir várias bobinas, testar uma amostra. Verificar aderência à tag, legibilidade após manuseio, disponibilidade de reposição e risco de desbotamento térmico.

### 6.2 Ordem de escolha da integração

1. Reutilizar mecanismo de geração de PDF/impressão já existente em PROD se ele servir ao tamanho e à qualidade exigidos. Avaliar impressão Web pelo driver do sistema com escala real de 100% e sem margens indesejadas.
2. Se o driver Web não suportar etiquetas, validar alternativa simples de exportação/compartilhamento de etiqueta pelo Web para aplicativo de impressão, desde que mantenha dimensões, código e quantidade. Pode ser solução inicial se a proprietária aceitar o fluxo.
3. Somente se necessário, implementar adapter Android de impressão Bluetooth/USB, com protocolo comprovado no modelo real (TSPL se suportado). Separar o layout da comunicação de hardware; evitar integração exclusiva dependente de app proprietário quando houver alternativa segura equivalente.
4. Se nenhuma opção funcionar com qualidade e previsibilidade, registrar impedimento e avaliar outro equipamento econômico. Não comprar equipamento profissional caro automaticamente.

Não prometer conexão direta via navegador Bluetooth/USB sem teste; pareamento, driver, permissões, protocolo e impressão externa são pré-condições. O app do fabricante pode servir para prova de conceito, mas não comprova integração Store&Connect. Não usar dados comerciais em app de terceiros sem avaliar exposição e obter autorização.

### 6.3 Restrição F10 e Android

O relatório de conclusão de 30/11/2026 registra o cutover F10 protegido como Web-only/online, com Android excluído das operações comerciais protegidas. Não presumir que a ativação F10 já ocorreu ou que o Android pode editar/cadastrar variantes.

Assim, priorizar seleção/atribuição de código no cliente Web autorizado. Uma eventual impressão Android deve operar apenas com leitura autorizada ou arquivo exportado, sem abrir writer, criar venda, migrar fila ou contornar as regras de exclusão do Android. Verificar se até o acesso de leitura é permitido pela política da loja; se não, usar caminho de impressão externo compatível sem autenticar um cliente comercial excluído. Não ampliar o F10 Android no F11 sem projeto e autorização específicos.

## 7. Plano de implementação por etapas

Cada etapa possui resultado verificável. Agrupar implementação e testes relacionados em um ciclo sempre que seguro; não solicitar autorizações fragmentadas para ações locais já autorizadas. Nenhuma etapa abaixo está executada neste documento.

| Etapa | Trabalho | Critério de encerramento |
|---|---|---|
| F11.0 — requisitos e equipamento | Obter foto/medidas da tag, definir adesivo, aprovar MVP, confirmar impressora e bobina; adquirir unidade/amostra somente após autorização | Formato e equipamento candidatos definidos; incertezas registradas |
| F11.1 — paridade dirigida | Consultar PROD e comparar HML somente em códigos, cadastro F10/simples, busca, impressão, elegibilidade e permissões; verificar status real da entrega anterior | Mapa curto de reuso, contratos existentes, diferenças mínimas e estratégia de identificação aprovada |
| F11.2 — identificação e checkout | Reutilizar lookup e identidade, completar lacuna comprovada de atribuição/busca; validar unicidade, histórico e concorrência; nenhum efeito na baixa antes da venda | Testes HML de simples/variante, conflitos, histórico e isolamento aprovados |
| F11.3 — layout e UI | Gerador de etiqueta em tamanho real, prévia, ação Imprimir etiqueta, seleção variante, quantidade e opção de preço aprovada | Layout legível, códigos reais decodificáveis, preço e identidade corretos |
| F11.4 — integração física | Testar driver/exportação/adapter aprovado; GAP, largura útil, cópias, conexão e falhas; usar dados HML sintéticos e equipamento autorizado | Etiquetas impressas, sem cortes/duplicações inesperadas, leitura estável; método de impressão documentado |
| F11.5 — homologação HML | Testar fluxo completo cadastro existente/novo → etiqueta → leitura → carrinho → venda confirmada → baixa única; regressão dirigida F10, checkout e cupom | Critérios da seção 8 atendidos; aceitação funcional em HML documentada |
| F11.6 — preparação PROD | Congelar artefatos, hashes, escopo de publicação, dependências, controle de disponibilização e reversão; confirmar planos/lojas | Autorização consolidada apresentada ao proprietário, sem mutação antecipada |
| F11.7 — publicação e piloto AMINAH | Após aprovação expressa e janela segura, publicar somente componentes necessários; confirmar recursos; etiquetar amostra de peças reais com operadora autorizada; realizar venda apenas se autorizada | Aceitação da proprietária, leitura e baixa correta comprovadas; registrar resultado e encerrar |

Depois do piloto, avaliar extensão para outras lojas e impressão em lote. Não tornar funcionalidade obrigatória nem liberar automaticamente para todos os planos.

## 8. Matriz mínima de testes e aceitação

Usar fixtures HML, IDs sintéticos, fontes e versões comprovadas. Não alterar asserções para obter aprovação. Testes históricos só substituem repetição quando o componente e o contrato permanecem inalterados.

| ID | Cenário | Resultado esperado |
|---|---|---|
| T01 | Produto simples com barcode existente | Código preservado; impressão e busca apontam para o item |
| T02 | Produto simples sem identificação | Atribuição autorizada, estável, sem duplicidade; impressão posterior |
| T03 | Variantes Preta M, Preta G e Branca M | Três identificações inequívocas; nenhuma seleção automática do pai |
| T04 | Código com zeros à esquerda | Impressão, leitura e digitação preservam o valor canônico |
| T05 | Código duplicado/colisão histórica | Recusa segura; não reassociar etiqueta antiga |
| T06 | Dois operadores atribuindo simultaneamente | Sem duplicidade ou sobrescrita indevida |
| T07 | Outra loja tenta consultar/alterar/imprimir | Sem exposição ou alteração de dados; controle existente preservado |
| T08 | Item arquivado, variante inválida ou acesso revogado | Bloqueio/mensagem explícita; nenhum fallback inseguro |
| T09 | Nome longo e caracteres acentuados | Texto legível, sem sobreposição ao barcode |
| T10 | Preço atual, preço oculto e preço alterado | Layout correto; checkout usa preço vigente |
| T11 | 1 e várias cópias de uma variante | Quantidade solicitada, mesmo código, nenhuma mutação comercial |
| T12 | Desconexão, falta de papel ou resposta incerta | Erro claro; reimpressão somente por confirmação humana |
| T13 | Impressão 50 × 30 ou formato final em escala real | Área útil e GAP respeitados, barcode completo e sem recorte |
| T14 | Leitor de caixa e digitação manual | Resolução exata; leituras repetidas seguem comportamento normal do carrinho |
| T15 | Venda simples confirmada após leitura | Uma venda, estoque correto, comprovante normal |
| T16 | Venda de variante confirmada após leitura | Uma venda, baixa da variante/lote corretos, outros saldos intactos |
| T17 | Pagamento dividido elegível após leitura | Reutiliza contrato vigente; uma venda e uma baixa, sem writer alternativo |
| T18 | Falha/timeout de confirmação | Mesmo tratamento de idempotência/recuperação existente; não reenviar com novo ID |
| T19 | Loja sem uso de F11 ou sem variantes | Fluxos originais continuam funcionando |
| T20 | Loja F10 protegida e dispositivo excluído | Nenhuma escrita/rota comercial indevida pelo Android ou offline |
| T21 | Reimpressão após mudança de preço | Código estável e dados vigentes; sem alteração de estoque |
| T22 | Teste físico com série de etiquetas | Proposta: 20 etiquetas consecutivas, todas legíveis no leitor real, sem cortes ou avanço incorreto; meta final aprovada na F11.0 |

Critérios de aceite: nenhuma identificação errada, colisão ou efeito comercial indevido; impressão legível no tamanho aprovado; leitor resolve item correto; compra/venda normal preservada; isolamento por loja; aprovação da operadora da AMINAH. Registrar resultado e evidência por caso, sem confundir teste local, teste físico e homologação PROD.

## 9. Implantação, segurança e preservação

- PROD é a base funcional; HML é o mesmo Store&Connect com infraestrutura, credenciais e dados próprios. Novas funções devem ser homologadas primeiro em HML. A exceção de homologação direta anteriormente concedida ao F10 não se estende ao F11.
- Ler AGENTS.md e docs/codex/CURRENT_WORK.md antes de executar. Confirmar versão efetivamente publicada e SDK do projeto; o relatório anterior indica Flutter 3.32.6 / Dart 3.8.1, a reconfirmar. Não atualizar dependências automaticamente.
- Nunca copiar dados comerciais, segredos, credenciais ou identidades PROD para HML. Não enfraquecer Auth, App Check, regras, papéis, isolamento, admissão ou idempotência.
- Preservar integralmente as duas tentativas protegidas no Samsung, pendências do Motorola e operações desconhecidas da CONECT_FARMA. Nenhum teste de F11 depende de consultá-las, limpá-las, reenviá-las ou sincronizá-las.
- Sem alteração em estoque/histórico, Asaas, plano, trial, regras fiscais ou checkout fora da menor integração necessária. Não realizar migração em massa de produtos existentes. Atribuir identificação somente aos itens selecionados e autorizados.
- Nenhuma publicação PROD, Play ou ampliação de IAM/infraestrutura sem autorização expressa. Não instalar em aparelhos protegidos. Usar dispositivo autorizado sem pendências.
- Se ocorrer falha, interromper a operação afetada sem retry automático; registrar causa e menor correção. Não fazer rollback automático.
- Reversão preferencial: desabilitar somente a nova ação/funcionalidade por mecanismo existente, se disponível, ou promover correção seletiva autorizada. Preservar os códigos já impressos e sua resolução; não retornar a versão que invalide etiquetas, variantes ou identidades comerciais. Se necessário, manter leitor/contrato compatível e corrigir à frente.
- Nenhuma nova infraestrutura de impressão em nuvem ou cobrança recorrente é necessária por padrão. Avaliar custo de leituras e geração de códigos somente se houver impacto demonstrado.

## 10. Entregáveis e registro de conclusão

- Especificação F11 revisada com decisões aprovadas, layout final e medidas reais da tag/adesivo.
- Evidência sucinta de paridade PROD/HML e contratos reutilizados.
- Código do gerador, interface e integração de impressão/lookup necessários, com testes versionados.
- Instruções de operação: bobina, configuração de impressora, como imprimir/reimprimir, colar e ler no caixa; tratamento de falhas e etiquetas com preço antigo.
- Relatório de testes locais e físicos HML; relatório de homologação funcional HML.
- Manifesto de publicação, versões/hashes, escopo nominal, procedimento de reversão e autorização PROD.
- Relatório de piloto AMINAH, aceite da proprietária e eventuais pendências reais.

Nome sugerido para o documento no repositório: `docs/F11_ETIQUETAGEM_E_IDENTIFICACAO_DE_PRODUTOS.md`. Registro de implementação sugerido: `SC_F11_HOMOLOGACAO_HML_<data>.txt` e `SC_F11_PUBLICACAO_E_ACEITE_PROD_<data>.txt`. Nomes e localização devem seguir AGENTS.md e convenções vigentes.

## 11. Pendências para decisão antes da implementação

- [ ] Receber foto e medidas da tag existente, especialmente a área livre abaixo da marca.
- [ ] Aprovar formato adesivo e layout final (incluindo preço opcional).
- [ ] Confirmar modelo exato da impressora, bobina, protocolo, driver e método de comunicação.
- [ ] Autorizar compra de equipamento/amostra, se necessária, e escolher dispositivo de teste sem pendências.
- [ ] Confirmar situação efetiva do F10 e encerramento seguro das entregas em curso.
- [ ] Aprovar MVP e elegibilidade comercial; verificar contratos de COD/barcode antes da decisão técnica final.
- [ ] Autorizar início da F11.0/F11.1, sem publicação ou alteração comercial.

## 12. Referências e limites desta especificação

- Conversa de planejamento de 30/11/2026: confirmação da proprietária sobre tags existentes, proposta de adesivo e botão de impressão; imagem conceitual AMINAH com Blusa Canelada, Preta/M, COD 000102 e R$ 79,90.
- Descrição da PT-260 enviada pelo proprietário: informações de anúncio, não testes ou especificação independentemente validada.
- `SC_CONCLUSAO_ENTREGAS_PROD_20261130.txt`, especialmente seções 1, 3, 9 e 11: restrições F10 Web-only, gates e cutover individual, preservação de identidades e pendências. O relatório é anterior à publicação em andamento; não demonstra o estado remoto atual.
- Regras permanentes do projeto: PROD como referência, HML isolado para desenvolvimento, correção mínima, autorização expressa para PROD e preservação de operações pendentes.

**Estado final deste documento:** proposta de planejamento. Nenhum código, repositório, dispositivo ou ambiente remoto foi alterado. As escolhas de Code 128, dimensões, adapter, preço opcional, matriz de testes e fases são recomendações técnicas a validar, não decisões de hardware ou implementação já homologadas.

</details>
