# F12 — Agilidade e Inteligência Operacional

Data: 07/12/2026. Primeira entrega: F12-A.1 — finalização da venda e retorno à Nova Venda.

## Divisão oficial

- F12-A: desempenho e experiência operacional.
- F12-B: cadastro assistido por código de barras.
- F12-C: cadastro inteligente mediante consulta externa.

F12-B/C reutilizam a [proposta documental existente](../planejamento/CADASTRO_INTELIGENTE_PRODUTOS_CODIGO_BARRAS.md). Não foram implementadas nesta etapa.

## Base e isolamento

Referência consolidada F11: feat/f11-consolidacao-prod-54, c21091f52e58179c7cc2125e924a739d6c3c48b1. Composição comercial adotada: fontes aprovados Android 1.0.11 (55), com seis formatos de scanner; AAB SHA-256 5b7b67a0b44691ce7e473895756d8de23821b95f4bf3a2dcf6253912d5c05f36. Essa referência prova o artefato local; não é confirmação de publicação na Play.

Candidata de fontes isolada: C:/Users/rodri/scbuild/f12a1hml. Apenas lib, assets e configuração de análise/lock aprovados, sem builds, chaves, Git, bancos ou operações protegidas copiados. Aproximadamente 12.66 MiB de fontes/assets, sem cópia volumosa de builds/caches.

## Causas verificadas e correções mínimas

1. Fluxo nativo de captura: após a confirmação e a decisão sobre cupom, o componente ainda exigia um toque adicional em Finalizar. Em HML, somente o resultado confirmed pode concluir no próximo frame, depois do término da oferta de cupom. Guardas de sessão/loja/revisão do carrinho são revalidadas. Captura offline, desconhecida, rejeitada, autenticação recusada e confirmedCachePending mantêm mensagens e fechamento explícito. O fluxo F10 de variantes já concluía após o cupom e não foi reconstruído.
2. Nova Venda recriava os streams informativos de categorias e dados da loja a cada reconstrução. Em HML, mantém as identidades dos streams vivos por loja, recebendo as atualizações normais do Firestore, e invalida ambos ao mudar a loja. Não é cache de snapshots nem dispensa de autorização. Produtos/pesquisa/consulta comercial não foram alterados.

Ambos os ajustes são condicionados ao Firebase store-connect-hml. Não foi introduzido gate remoto, alteração de contrato transacional ou dependência nova.

## Validação direcionada

20 testes locais aprovados, com widgets reais NativeSaleCompletion, PostSaleReceiptPrompt e NewSaleScreen e dados/Firebase simulados. Contemplam estados protegidos, fechamento uma única vez, preservação do comportamento padrão, mudança de contexto, oferta de cupom antes da navegação, falhas/identidade do cupom, pesquisa por COD, estabilidade de streams e troca de loja.

Os testes da Nova Venda exigiram correções na fixture: identidade Firebase HML em lugar do projeto fictício 123 e contadores ligados à instância que FlutterFire mantém. Não foram removidas ou relaxadas as asserções. Os erros intermediários permanecem nos logs, com as verificações afetadas aprovadas ao final.

Análise direcionada: zero erros/zero warnings; 36 infos de estilo/contexto, sem limpeza ampla. Diff verificado. Lock, contratos transacionais, worker, ledger, variantes e checkout comercial preservados por SHA-256. Índice/staged originais e AAB55 preservados.

Não foi medida latência em dispositivo/rede real. Não foi localizada a gravação Screen_recording_20261206_232959.mp4 nos locais direcionados consultados. Os ganhos demonstrados são um toque redundante eliminado no fluxo nativo confirmado e streams estáveis nas reconstruções testadas; não há alegação de redução medida do tempo do backend ou homologação comercial.

## Estado final

Implementado e validado LOCALMENTE em composição HML; não publicado em HML/PROD. Nenhum build APK/AAB/Web, commit, push, dispositivo, venda real ou sincronização/recuperação de pendências. Próximo passo: homologação operacional HML com artefato/publicação especificamente autorizados, mantendo as referências F11 e o checkout original intactos.

Evidências locais: C:\Users\rodri\Documents\ChatGPT\Store&Connect\f12a1-finalizacao-hml-20261207; patch F12_A1_HML.diff e validation.json. Não aplicar os fontes indiscriminadamente sobre o checkout original sujo.

## Observação operacional — latência da primeira venda — 07/12/2026

Por decisão expressa do proprietário, a latência da primeira venda permanece em observação. Esta anotação não atribui uma causa técnica, não encerra a observação e não autoriza alterações de cobrança/minInstances, mecanismos de aquecimento ou implementação de monitoramento. A sequência atual da F12 permanece preservada. A futura Central de Observabilidade e Monitoramento Proativo está apenas planejada, sem desenvolvimento iniciado e sem numeração definitiva atribuída.
