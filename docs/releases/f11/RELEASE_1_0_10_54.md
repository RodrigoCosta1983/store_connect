# F11 — release consolidado 1.0.10 (54), 06/12/2026

## Estado real

Desenvolvimento concluído. Web HML manual e câmera Android HML física aprovados pelo proprietário. Web PROD publicada. AAB 54 gerado/assinado/validado; proprietário informa envio manual à Google Play, em análise. Não houve consulta de estado Play pelo agente. Homologação comercial Android PROD 54, confirmação consolidada Web PROD em ambas lojas e impressão física AMINAH pendentes.16 KB estático aprovado; execução física não comprovada.

| Referência | Identidade |
|---|---|
| Web PROD | cd8adcfe5530718b / release 1796527627441000; main.dart.js SHA-256 0d3ed3a6905ecfa4b4f77e95814b22818422f2bf96e61c58a10d765606c37982 |
| Android PROD | 1.0.10 (54), com.storeeconnect.app, Firebase store-connect-app |
| AAB privado | releases/android/1.0.10+54/storeconnect-prod-1.0.10+54.aab;63023081 bytes; SHA-256 06e26e936a726a6d3f94e9c40c892b8f00079965249e68ae9dcb4aed33d76302 |
| Web HML | 1aaaf9d75baf7fbf / release 1796525251291000 |
| APK HML homologado | 1.0.9 (53); SHA-256 f0e1579e655c2f9ce940b1d474686a5cadd02a21afd60816c64abe3b4e65d033; sem último QR ampliado exclusivo da Web |
| AAB 53 preservado | releases/android/1.0.9+53/storeconnect-prod-1.0.9+53.aab; SHA-256 f386f009b13ad3f840218cf783a85481ee88bfef9b980e05d4ef07d5b47f8d01 |

## Fontes e testes

Raiz: composição Android PROD 54 efetivamente compilada, base ef59c654 mais F11 aprovado. Web PROD mantém seus overrides comerciais legítimos, não foi substituída por HML. Quatro composições em deploy/f11/{prod,hml}/{android,web}/source-manifest.json: cada caminho aponta para fonte raiz ou override exato e seu SHA-256. Byte differences por plataforma preservadas; não trocar helpers.
Helper Android oficial: lib/services/prod_f10_target.dart SHA-256 30b44aa1f67767fd486d5a71af77c299b3dc7596da69e1cd94ba4e44508819cd. Inclui isF10AndroidCandidate, isF10OnlineStore e requireAndroidF10Admission. O helper Web específico NÃO contém essas funções e não pode substituí-lo. O erro anterior foi corrigido apenas restaurando o arquivo oficial;18 arquivos analisados, 0 erros/0 warnings, 4 testes de promoção reexecutados PASS.
Testes aprovados: test/f11_prod_promotion_test.dart para PROD; fontes HML em deploy/f11/tests/hml. Estes devem ser copiados para test/f11-hml/ na composição HML para execução futura autorizada, preservando imports relativos entre fixtures/testes. Variáveis F11_QR_OUTPUT e F11_QR_LAYOUT_OUTPUT definem saída sintética local; não apontar para dados comerciais. Nenhuma asserção modificada nesta consolidação, nenhum teste comercial repetido.
Evidências aprovadas em approved-evidence.json e android-1.0.10+54.json. QR ampliado:5testes,132PDFs/264páginas,264decodificações independentes203/406 dpi; Code 128 idêntico à referência nos vetores/raster dos quatro casos comparados. Bundle: assinatura oficial,714 entradas assinadas,172 hashes de inputs,8 ELF64 e PAGE_ALIGNMENT_16K aprovados. Atestação real Play Integrity não foi repetida em aparelho.

## Reprodução autorizável — não executada pela consolidação

1. Partir desta branch/commit em diretório isolado. Escolher UMA composição; para reproduzir Web/HML aplicar somente os caminhos e bytes indicados pelo manifesto correspondente sobre a base, sem levar overrides de outra plataforma. Não misturar o helper Web com Android. Nunca copiar o checkout original sujo inteiro.
2. Fixar Flutter 3.32.6/Dart 3.8.1, Java 21.0.12.101, Gradle 8.12, AGP 8.7.3, compile/targetSDK 36 e NDK 27.0.12077973, lock aprovado SHA-256 00222efda04c56ec1f9d36e9e7c1e555a9da8e66987b95249f662c33c242cf77. Dependências Pub não atualizadas; scanner nativo16.1.0 adicionado só aos flavors HML/prod das composições apropriadas.
3. Preparar referências locais SDK/Flutter e wrappers/registros gerados com a toolchain existente. local.properties/key.properties, keystore, ADC e tokens ficam privados. O manifesto registra hashes de bootstrap externo quando pertinente; não substituem os executáveis existentes. Assinatura PROD aponta para a chave oficial no Windows; HML usa assinatura de compatibilidade separada. Não transferir chaves.
4. Android somente em caminho sem espaços ou caracteres especiais, por exemplo C:/Users/rodri/scbuild/f11prod54. Não usar Store&Connect como raiz de compilação: o wrapper Windows separou o caminho em '&'. Alterar PATH/JAVA_HOME somente no processo; não modificar o Windows global.
5. Verificar hashes com python scripts/f11/verify_references.py. Para os arquivos raiz, só é aceita normalização Git de finais de linha quando produz o hash exato; overrides preservam bytes integrais. Preparação local deve reproduzir esses bytes antes de compilar. Reconfirmar numeração Play antes de novo artefato autorizado.

Comando Android PROD comprovado:

```powershell
flutter build appbundle --release --flavor prod -t lib/main_prod.dart --no-pub --dart-define=F10_ANDROID_ONLINE_CANDIDATE=true --build-name=1.0.10 --build-number=54
```

Web PROD comprovada (chave pública App Check específica PROD, nunca HML):

```powershell
flutter build web --release -t lib/main_prod.dart --no-pub --dart-define=F10_FARMACIA_PREPARED_WEB=true --dart-define=F10_WEB_APPCHECK_PROVIDER=recaptcha-enterprise --dart-define=F10_WEB_APPCHECK_SITE_KEY=<CHAVE_PUBLICA_PROD_CONFERIDA>
```

Web HML: lib/main_hml.dart, --release --no-pub e WEB_APPCHECK_SITE_KEY pública específica HML. Android HML: --flavor hml, lib/main_hml.dart e F10_ANDROID_ONLINE_CANDIDATE=true. Não passar caminhos absolutos contendo '&' a flutter.bat; usar entrypoint relativo e argumentos Windows já conferidos. Os manifests preservam defines públicos utilizados; não há credenciais de assinatura/ADC nos registros.
Validação do AAB: bundletool 1.18.3 validate/dump manifest/config; jarsigner verify e keytool printcert; certificado de upload SHA-256 b7ab1f3cb47a88aa728620011017fb0f81c728cbbbf68a86a930ba9db1ec25c7; recursos Firebase PROD, dependência scanner16.1.0, CRC/digests e segmentos ELF64>=16 KB, offset/endereço virtual congruentes. Não promete execução física16 KB nem atestação antes da entrega Play. APK/AAB não são versionados no Git comum.
Validação Web: abertura real em Chrome isolado antes/depois do release, App Check inicializado, sem exceções; baseline LIVE imediatamente antes; comparar caminhos/hashes Gzip/estados de 54 arquivos e dois recursos reservados Firebase; preservar configuração e rotas. Não basta HTTP 200. Não executar comandos de deploy durante consolidação.
Sessão Web antiga deve ser recarregada normalmente; não limpar cache, IndexedDB, SQLite, filas ou dados locais do proprietário. Nenhum rollback/retry automático. Um rebuild autorizado pode variar metadados/compilador: manifestos comprovam fontes; não se promete hash binário necessariamente idêntico.

## Preservação e próximas confirmações

Raiz functions/, Rules/IAM/admissões/gates e contratos F10 não mudaram. Resolvedor autoritativo anterior e seus testes continuam no checkout original/relatórios locais, não ativos/publicados. Índice original, quatro documentos staged, trabalhos independentes, backups, AAB 53/54, APKs HML e dispositivos protegidos preservados. Nenhuma nova compilação/publicação nesta consolidação; somente commit seletivo e push da branch própria. Não foi feito merge em main/master.
Pendências comerciais são as listadas em state-20261206.json; otimizações futuras não foram iniciadas.
