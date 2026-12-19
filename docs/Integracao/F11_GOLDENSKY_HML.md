# F11-GS.3 — GoldenSky HML 68

Base funcional: HML 67, APK instalado SHA-256 A9B4880AD41B1D33680AD32863C72CF5C1EDC048B7CD67E04876D0DB553151F5. Fontes verificadas pelo manifesto android-source-manifest.json do ciclo f15-nome-cliente-hml-20261216, com 291 entradas. As três entradas de flavor PROD não foram materializadas. Dos 288 arquivos HML/comuns, somente cinco foram alterados para a integração.

GoldenSky utiliza o diálogo F11 e seu PDF verificado. A opção Android HML 50 × 30 mm seleciona impressora pareada, guarda a preferência local e solicita confirmação do lote. O canal HML rasteriza em 384 pontos e envia pelo SDK autorizado pelo fornecedor conforme informado pelo proprietário. Escrita incerta não é repetida. O envio não comprova impressão física. O fluxo convencional permanece disponível.

O SDK usa cancelDiscovery e exige CONNECT/SCAN no Android moderno. O avanço LF verifica o retorno de sendByteData porque setPrinter ignora falhas de escrita. Não há atualização de firmware. O PDF temporário é removido ao término normal do processamento.

Testes direcionados 3/3 PASS com canal simulado e PDFs de produto simples/variante. Build HML 1.0.24+68 concluído. O build exibiu diagnóstico Kotlin de metadata 2.3 versus 2.0 no Firebase Auth, mas terminou com exit 0. O APK contém as 22 entradas de registro de plugins, o canal e o SDK. Não houve homologação Bluetooth física.

APK C:/Users/rodri/scbuild/f11-gs3-hml68/storeconnect-hml-1.0.24+68-goldensky.apk
SHA-256 67B7CE9761A166A13222C66AB2C87D5272A9D9AEB4B34DA77B7B2075D4A86F85
Assinatura HML SHA-256 89610beaf4bb01a5198c9a656f0849f27fec7a775bdf8c43f7aff0dcaa00911a

Instalação única install -r no SM-A156M/RQCX201WJDZ após confirmação do proprietário de ausência de pendências e janela sem uso. Versão anterior 67, posterior 68. Hash do base.apk instalado corresponde ao candidato. Aplicativo não aberto pelo agente. Homologação física pendente. Conferir uma etiqueta, leitura, preço e avanço antes de variante/lote. Em resultado incerto conferir a impressora antes de novo envio.
## F11-GS.3 — conexão independente no HML 69

A tela de etiquetas consulta a preferência local e exibe a impressora pareada selecionada e o estado do transporte. Selecionar e conectar são ações distintas. O botão de conexão aciona apenas o SDK, sem documento nem etiqueta. O SDK oficial mantém sua sequência interna limitada de estabelecimento, autorizada pelo proprietário. O aplicativo só habilita o envio GoldenSky após o evento SUCCESS e a confirmação de isConnected, revalida o transporte no envio e entre etiquetas, conserva a conexão entre envios e encerra o transporte ao desconectar, trocar de impressora, perder a conexão ou encerrar o canal Android. Em resultado incerto, encerra a sessão e requer nova ação do usuário. A saída convencional continua disponível.

GoldenSkyHmlChannel.kt controla o transporte HML e registra código do evento, tipos disponíveis e tempo esgotado sob a tag GoldenSkyHmlChannel. Os registros adicionados excluem endereço Bluetooth, conteúdo do documento e mensagens brutas de exceções. O log anterior mostrou duas tentativas internas com o socket em INIT. O Dlabel conectou ao mesmo equipamento por Bluetooth clássico conforme o proprietário. A causa raiz na integração Store&Connect permanece aberta e requer confirmação física.

goldensky_hml_printer.dart fornece o contrato Flutter do canal. product_label_dialog.dart apresenta os estados e confirma o envio explícito. O PDF, as dimensões, a rasterização e o JAR oficial foram preservados. Sete testes Flutter passaram, incluindo canal simulado, falha de conexão, perda, desconexão, envio único e impressão convencional. A simulação não comprova a conexão física.

Build HML 1.0.25+69 concluído. APK C:/Users/rodri/scbuild/f11-gs3-hml69/storeconnect-hml-1.0.25+69-goldensky.apk, SHA-256 C7194936573CF956207D2D811CE402CADB47C076C45F6BE6FD8E5F6648180F66. Atualização única pelo adb install -r no Samsung SM-A156M / RQCX201WJDZ, com assinatura HML compatível e ausência de pendências confirmada pelo proprietário. Versão e hash do APK instalado conferidos após a atualização. Homologação física pendente.

## F11-GS.4 — raster ESC/POS e identificação Bluetooth

O HML 69 passou a altura do bitmap ao terceiro argumento de PrinterInstance.printImage. No SDK AndroidPrint-SDK3.0 esse argumento controla o modo GS v 0, com máscara & 1. Uma altura ímpar selecionava largura dupla. A implementação HML 70 passa modo normal, conserva 384 pontos e altura proporcional e prepara cada lote com ESC @, GS L 0 0 e ESC a 0. A inicialização segue o exemplo do fornecedor. Os comandos de avanço e verificações de envio permanecem. O PDF de etiquetas e o SDK binário permanecem íntegros. Referência do modo raster em https://download4.epson.biz/sec_pubs/pos/reference_en/escpos/gs_lv_0.html.

O painel de etiquetas identifica homônimos pelo endereço Bluetooth, mostra o estado do transporte e organiza os botões GoldenSky e convencional em coluna. Continua a usar a preferência local pelo endereço. O log HML 69 confirmou um socket com final 5D:BC seguido de SUCCESS no mesmo processo, compatível com o endereço informado pelo proprietário.

Testes Flutter direcionados 7/7, incluindo troca entre impressoras homônimas, e teste Kotlin de geometria e comandos aprovados. O Kotlin conferiu 384 × 231 para página de 141 × 85 pt e 384 × 230 para 142 × 85 pt. A largura física útil e o alinhamento no papel ainda requerem homologação.

HML 1.0.26 (70) construído e instalado uma única vez no Samsung SM-A156M / RQCX201WJDZ com adb install -r. SHA-256 do APK instalado verificado: BD60EB313F4FE44AD374DCDB6F6B77E98F25CD364AE4E9263AA011A9D89EC630. Homologação física pendente.

## F11-GS.5 — Impressoras e etiquetas no HML 71

O menu Configurações oferece Impressoras e etiquetas nas lojas com o recurso de etiquetas e a integração Android HML ativos. PrinterSettingsScreen verifica o escopo existente do F11 antes de abrir e antes de operar. A tela concentra método preferencial, seleção por endereço, estado, conexão, desconexão, nome personalizado, formato preferencial e confirmação de uma etiqueta sintética. O teste não cria registros comerciais.

GoldenSkyHmlPrinter segue usando um único canal e transporte. O canal Android armazena preferências por UID e loja no SharedPreferences existente, mantém a sessão na navegação quando o escopo é o mesmo e encerra o transporte ao mudar de escopo. A seleção global do HML 70 não tinha vínculo com usuário ou loja. Ela é migrada uma vez para o primeiro escopo de etiquetas HML validado após a atualização. A conexão exige ação explícita. A tela do produto usa o formato preferencial na abertura e dá foco à ação do método preferencial quando disponível. O PDF segue adequado à impressão convencional mesmo sem impressora Bluetooth. O perfil nativo continua restrito ao 50 × 30 mm e ao equipamento testado.

O proprietário confirmou centralização, conexão persistente e leitura do código de barras na EY-260 com HML 70. A análise conferiu a conversão monocromática por luminância, limiar 160, escala uniforme e largura de 384 pontos sem ampliação interna. As margens e módulos pertencem ao PDF canônico. A rasterização foi mantida porque não se demonstrou melhoria de nitidez que preserve a leitura física já comprovada. Sem ajustes de densidade ou firmware. Testar a qualidade final na impressora.

Build HML 1.0.27 (71) concluído com identidade store-connect-hml conferida no APK. Doze testes Flutter e um Kotlin aprovados. Instalação única verificada no Samsung SM-A156M / RQCX201WJDZ. SHA-256 088B2E79A50C0F644F4CB57444671C3107AB8A4B3F1B8EB7F314ECEFEEB5ABC9. Homologação física pendente.

## F11-GS.6 — tipografia e avanço GAP HML 72

O menu Configurações agrupa os links existentes no fim e acrescenta descrição e seta à entrada Impressoras e etiquetas. Para 50 × 30 mm, o gerador canônico usa nome da loja na mesma fonte regular e tamanho do COD: 7 pt no Code128 e 6 pt no QR. O nome do produto passa de 7,2 a 7,8 pt, Helvetica Bold. Os demais formatos e os valores, códigos e dimensões dos gráficos permanecem. O bloco QR usa alinhamento central com espaçamento normal entre textos, substituindo espaço distribuído.

O proprietário relatou que a posição da próxima etiqueta exige FEED, com desperdício. A causa ainda não foi comprovada. A sequência inclui LF depois de cada raster. O SDK consultado documenta avanço por linhas ou distância, mas não identificou comando para parada no próximo GAP. É necessária a documentação específica do fornecedor para GS-MTP260, sensor GAP e comportamento entre etiquetas, inclusive orientação sobre LF. A sequência foi preservada. Homologação física pendente.

Build HML 1.0.28 (72) gerado e instalado uma vez no Samsung SM-A156M / RQCX201WJDZ com dados preservados. Firebase HML, assinatura, versão e hash instalados verificados. SHA-256 6192603D7A2EF2913D5970B73C2C008AA08C9B8B192AD6CA5C1C8E94E873FD00. Tipografia e GAP aguardam homologação física. GAP permanece pendente de informação do fabricante.

## F11-GS.7 — HML 73

O proprietário informou melhora física das etiquetas HML 72. Em 50 × 30 mm, o gerador canônico usa como preferências Helvetica regular 10 pt para a loja, Helvetica Bold 9 pt para o produto e Helvetica regular 7 pt para o COD. A escala proporcional reduz os textos conforme o espaço. O QR preserva a dimensão e suas margens, com 1,5 pt entre grupos de textos. O Code128 preserva largura, altura e margens do código. Os ramos dos demais formatos mantêm o fluxo anterior.

Foram renderizados exemplos locais de Code128 e QR normais e longos, com e sem preço e variante. O corte de preço identificado na primeira versão foi corrigido na distribuição vertical. Os nomes longos ficaram visivelmente menores e exigem avaliação física de legibilidade. Treze testes Flutter de gerador e formatos passaram. Os testes Bluetooth anteriores foram reutilizados. GAP segue pendente de orientação do fornecedor, sem alteração na sequência ESC/POS.

Build HML 1.0.29 (73), Firebase store-connect-hml, instalado uma vez com adb install -r no Samsung SM-A156M / RQCX201WJDZ, após confirmação do proprietário e conferência de assinatura e versão. Hash instalado conferido. SHA256: FCCC6CAB82F0E2B59C1683A8E58B5F559833B960687BCB80147E57DEC91BB56F. Homologação física pendente.

## F11-GS.8 — captura HCI Dlabel e posicionamento GAP

Captura 02:59 informada pelo proprietário, com HCI ativo até a coleta. Registro ACL da EY-260 foi reconstruído em L2CAP/RFCOMM. Fluxo observado: 1D 0E, cabeçalho GS v 0 1D 76 30 00 32 00 F0 00, 12.000 bytes raster e finalização 1D 0C 0A 0A 0A. A HML 73 usa raster 384 pontos e LF após cada etiqueta. O proprietário relatou posicionamento final correto pelo Dlabel, mas não se isolou o efeito de cada comando nem a compatibilidade específica da GS-MTP260. Solicitar confirmação técnica do fornecedor antes de qualquer implementação. Nenhum comando foi enviado pelo agente e nenhuma alteração funcional foi feita. O relatório local F11-GS.8 contém os detalhes e o histórico de horários.

## F11-GS.10 — HML 75 homologada
O proprietário aprovou os dez critérios físicos e o posicionamento GAP na versão 1.0.31 (75).
SHA-256 APK: 4D963F2BB5394523B269012D1C50E6038FA4858C455C2B0CE0F6C7C6A1DC6E87.
Build: flutter build apk --release --flavor hml -t lib/main_hml.dart --build-name 1.0.31 --build-number 75 --no-pub --dart-define=GOLDENSKY_HML=true
