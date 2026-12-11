# F12-A.2 — Pagamento dividido e apresentação do painel

Data: 07/12/2026. Estado: implementado e validado localmente em HML; sem novo build ou publicação. Candidata: C:/Users/rodri/scbuild/f12a1hml.

## Correção comercial de interface já aprovada

O retorno válido de pagamento dividido era invalidado por uma reconstrução sem mudança real de contexto. A correção, comparada ao PROD55 e validada em dez casos, permanece integralmente preservada. R$366,00 distribuídos em R$100,00/R$266,00 chegam ao fluxo existente; mudanças reais de carrinho/conta/loja/notas continuam recusadas. Cupom exige confirmação válida e reconhecimento local; o retorno à Nova Venda permanece automático. Relatório anterior: STORECONNECT_F12_A2_CORRECAO_PAGAMENTO_DIVIDIDO_20261207.txt.

## Otimização pontual do diálogo

Somente lib/widgets/split_payment_dialog.dart foi complementado nesta etapa. Antes, editar um valor reconstruía todos os DropdownButtonFormField, suas opções e callbacks, embora as formas selecionadas não tivessem mudado. Agora os widgets imutáveis dos seletores são reutilizados por linha. A reutilização é invalidada ao trocar, adicionar ou remover formas. Não se armazenam em cache valores monetários, resultado de validação, carrinho, identidade ou permissões. Total/restante/validação continuam recalculados e o contrato Navigator de retorno permanece o mesmo.

## Verificações que permaneceram intactas

O painel já renderiza enquanto a consulta informativa da configuração PIX está pendente; não foi demonstrado que essa leitura bloqueasse sua abertura. Preferências e configuração PIX já eram iniciadas assincronamente. Nenhuma consulta foi removida, adiada ou trocada por cache. A prontidão comercial de variantes permanece obrigatória antes de habilitar pagamento. Envio, persistência, Auth/App Check, escopo, revisão, idempotência, estoque e confirmação não foram modificados.

## Medições locais e limites

Mesmo teste do diálogo real, 30 edições: 714 ms antes e 579 ms depois, incluindo o custo do harness Flutter e da interação sintética. Os dois seletores iniciais passam de zero para dois widgets reutilizados por edição. Uma comparação local única não é medição do A15, rede ou backend e não garante redução equivalente na abertura/toque reais. Não se mediu nem investigou a primeira venda.

Formatação monetária: 2.000 chamadas levaram 24 ms na referência; custo pequeno para justificar alteração adicional. Modelo e formatação ficaram byte a byte intactos. A medição posterior de 21 ms no mesmo código é variação de execução, não ganho atribuído à mudança.

## Testes e preservação

44 evidências anteriores (20 +14 +10) e fontes de teste preservados, sem repetir suas suítes. Oito novos testes dirigidos aprovados: identidade dos seletores ao digitar, 30 edições, invalidação ao trocar/adicionar/remover formas, equivalência do formatador mantido, medição do formatador, abertura antes da leitura PIX, prontidão comercial obrigatória e retorno exato de métodos/centavos pelo Navigator. Análise: zero erros/zero warnings; 5 infos, sem limpeza ampla.

As correções de ciclo de vida e fundo neutro do cupom da F12-A.2 anterior estão intocadas, assim como F12-A.1, funcionalidades F10/F11, lock/SDKs e artefatos oficiais. A latência da primeira venda permanece em observação por decisão expressa do proprietário. Observabilidade não iniciada. Nenhuma alteração em PROD, infraestrutura, dispositivos ou operações protegidas. Nenhum build, deploy, commit ou push.

## Próxima composição

Manifest atualizado para próxima compilação conjunta autorizada: C:\Users\rodri\Documents\ChatGPT\Store&Connect\f12a2-painel-pagamento-hml-20261207/SOURCE_MANIFEST_NEXT_HML_BUILD.json. O arquivo NEXT da correção anterior também aponta para esta composição; sua versão anterior foi retida localmente. O APK F12-A.1 existente (31e45992f47c963a3f6931591d4f0d0ea8a87429228863a990facf0bbe906353) foi preservado e não contém as correções/otimizações de fontes da F12-A.2. A homologação física permanece futura.

Evidências e diff: C:\Users\rodri\Documents\ChatGPT\Store&Connect\f12a2-painel-pagamento-hml-20261207. Relatório: STORECONNECT_F12_A2_OTIMIZACAO_PAINEL_PAGAMENTO_20261207.txt. Não iniciar F12-A.3/B/C por este registro.
