# F12-A — consolidação seletiva preparada — 11/12/2026

## Referências e escopo

Base Git c21091f52e58179c7cc2125e924a739d6c3c48b1, no checkout isolado existente. Fontes oficiais PROD55/PROD56 e HML conferidos por seus manifests. A raiz corresponde aos fontes comerciais PROD56; nenhuma correção comercial nova. As dez diferenças da PROD55 ausentes da consolidação F11 foram incorporadas como pré-requisito aprovado, incluindo etiquetas completas e scanner de seis formatos.

AAB56 de referência, não selecionado: releases/android/1.0.12+56/storeconnect-prod-1.0.12+56-f12-a-farma.aab, SHA25667995af630d46b096c61adb43402437dc313b210a46839413aab661718c3704d. Os defines são F10_ANDROID_ONLINE_CANDIDATE=true e F12_A_ANDROID_FARMA_CANDIDATE=true. FirebasePROD/AppID/plataforma/Store ID exatos restringem F12-A à CONECT_FARMA; AMINAH e demais lojas conservam o ramo anterior.

## Correções pontuais do analisador

Configuração SDK/candidatas tinha flutter_lints sem exclusões; o original recebeu antes desta preparação quatro exclusões gerais próprias, não copiadas. Foram adicionadas à composição isolada somente as sete exclusões históricas explícitas: deploy/f10/web-reference/overrides/**, tools/android_native_diagnostic/build/**, deploy/f11/prod/android/overrides/**, deploy/f11/prod/web/overrides/**, deploy/f11/hml/android/overrides/**, deploy/f11/hml/web/overrides/**, deploy/f11/tests/hml/**. Nenhuma regra desativada, nenhum arquivo histórico corrigido para mascarar erro, nenhum teste ativo excluído.

As quatro referências F11 contêm cópias congeladas com seus próprios contratos históricos; os testes congelados em deploy/f11/tests/hml são da API antiga, não testes ativos da raiz atual. Continuam íntegros por SHA256. O teste oficial dos seis formatos está agora em test/f11_scanner_six_formats_test.dart e permanece sob análise.

tool/validar_cupom_canonico.dart foi recuperado byte a byte da candidata final de cupom de30/11 e confirmado contra segunda cópia SDK-pinned: SHA256ab96bfb4be8bd9274784f45ee6f9bc3d8dfe60fa5e84050bd3be41aee205b094. A carga do teste revelou duas dependências transitivas ausentes na consolidação antiga, recuperadas da mesma referência e idênticas ao original: test/support/sales_characterization_firestore.dart e test/fixtures/sales_characterization_fixtures.dart. São mocks/fixtures originais sintéticos, não substitutos inventados. Proveniência em deploy/f12/CUPOM_HELPER_PROVENANCE.json.

Análise final: {"errors":0,"warnings":16,"infos":253}, Flutter3.32.6 analyze --no-pub, exit1 por warnings/infos mantidos. Teste diretamente afetado: android_receipt_route_test.dart, seis casos aprovados para PRO/Business, A4/térmico/compartilhamento, Firestore e impressão simulados; não é impressão física. Avisos Helvetica Unicode e demais lints independentes não foram corrigidos.

## Preservação das referências

34 ponteiros de manifests F11 que dependiam da antiga raiz foram realocados para cópias .source com hashes históricos idênticos, antes de atualizar a raiz. O verificador F11 passou para os quatro ambientes. Novos snapshots F12/PROD55 usam também arquivos .source quando diferem da raiz: são dados de recuperação exatos, não fontes ativos do analisador. Não foram modificadas as cópias históricas .dart.

## Homologação e planejamento

O proprietário informou aprovação funcional em10/12/2026 somente na CONECT_FARMA: abertura, vendas, split, variantes, pop-up de cupom, retorno automático e estoque. Evidências automatizadas e validações do AAB são registros distintos. AMINAH e impressão física não declaradas homologadas. Latência da primeira venda permanece em observação; nenhum aquecimento/minInstances.

F12-B é a próxima etapa HML; F12-C aguarda F12-B; gestão/fechamento de caixa depois de toda a F12. Os três documentos de planejamento aprovados foram copiados integralmente, sem alteração de conteúdo. Nenhuma implementação de backlog foi iniciada.

## Estado Git e procedimento proposto

Nenhum stage, commit ou push nesta preparação. Branch atual isolada: feat/f11-consolidacao-prod-54, HEAD c21091f. Propõe-se, somente após aprovação explícita, criar feat/f12-a-consolidacao-prod-56 no mesmo checkout, sem nova worktree, e adicionar apenas a lista NUL de caminhos aprovada. Conferir blobs staged contra hashes antes de commit/push. Não usar git add global, reset, stash, clean, merge ou force-push. O original continua intocado.

Nenhuma publicação/build/dispositivo/alteração remota; Functions/Rules/IAM/admissões/writer e dados comerciais preservados. Lista exata e evidências finais acompanham o relatório local STORECONNECT_F12_A_PREPARACAO_CONSOLIDACAO_GITHUB_20261211.txt.
