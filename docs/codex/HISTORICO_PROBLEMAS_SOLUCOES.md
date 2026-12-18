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
