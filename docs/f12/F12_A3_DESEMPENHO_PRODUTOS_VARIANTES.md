# F12-A.3 - Desempenho de produtos e variantes

Data de validacao local: 2026-12-07 16:49:56. Candidata: C:\Users\rodri\scbuild\f12a1hml.
Referencia: fontes Android PROD55 locais conferidos por hash; isso nao confirma a distribuicao Play. A exportacao parcial nao substitui o repositorio completo.

## Ajustes

- Nova Venda (HML): projecao temporaria por execucao do builder, com dados de cada documento decodificados uma vez e nome normalizado uma vez para ordenacao. Sem cache entre snapshots, sem nova leitura remota, sem alteracao dos filtros ou da identidade do grid.
- Resumo informativo de variantes: minimo/maximo em uma passagem, sem ordenar lista de precos; validacoes e fallback de preco-base mantidos. Nenhuma mudanca nas consultas obrigatorias de selecao de variante, carrinho, estoque comercial ou F12-A.1/A.2.

## Validacao

6 novos testes e 5 regressoes direcionadas (Nova Venda, COD, troca de loja, saldo e reordenacao), 11 nesta execucao. Evidencias dos 52 anteriores preservadas; cinco foram reexecutados, nao contados como novos. Analise direcionada com codigo de saida zero, warnings fatais, infos permitidos.
Metrica sintetica local (nao latencia de rede ou aparelho):
F12_A3_PROJECTION docs=1000 beforeReads=24049 afterReads=1000 beforeUs=32036 afterUs=3814

Logs e manifest: C:\Users\rodri\scbuild\f12a3-validacao-20261207-164931-b9e0bfae. Manifest anterior preservado. Nenhum APK/AAB, deploy, Firebase remoto, ADB, commit ou push. Latencia da primeira venda em observacao; observabilidade nao iniciada. Homologacao fisica pendente. F12-A.4/B/C nao iniciadas.