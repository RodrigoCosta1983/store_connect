# STORE&CONNECT — CADASTRO INTELIGENTE DE PRODUTOS POR CÓDIGO DE BARRAS

**Data:** 06/12/2026
**Status:** Funcionalidade planejada — desenvolvimento não iniciado.

## 1. OBJETIVO

Agilizar o cadastro de produtos no Store&Connect por meio da leitura do código de barras original do fabricante, reduzindo a digitação manual, os erros de cadastro e o tempo de implantação de novas lojas.

A funcionalidade deverá beneficiar principalmente:

- Farmácias.
- Perfumarias.
- Supermercados.
- Lojas de cosméticos.
- Lojas de roupas.
- Distribuidoras.
- Demais estabelecimentos comerciais.

## 2. REUTILIZAÇÃO DO F11

Reutilizar integralmente o leitor Android desenvolvido no F11, incluindo os formatos previstos para a versão 55:

- Code 128.
- QR Code.
- EAN-13.
- EAN-8.
- UPC-A.
- UPC-E.

Não criar outro leitor, mecanismo de identificação ou estrutura de cadastro desnecessariamente.

Antes da implementação, consultar os campos e contratos existentes em PROD, incluindo COD comercial, código de barras do fabricante e identificação de variantes.

## 3. ETAPA A — CADASTRO ASSISTIDO PELA CÂMERA

Adicionar ao formulário de cadastro de produtos um botão de leitura pela câmera.

### Fluxo operacional

1. O lojista acessa Cadastrar Produto.
2. Seleciona a opção de leitura do código de barras.
3. Aponta a câmera para a embalagem.
4. O sistema identifica o código.
5. Verifica se existe produto ou variante correspondente na própria loja.
6. Preenche o campo de identificação apropriado.
7. O lojista completa os demais dados.
8. Confirma o cadastro.

### Regras

- Preservar zeros à esquerda e dígitos verificadores.
- Manter os códigos como texto.
- Não sobrescrever CODs existentes automaticamente.
- Permitir utilizar o código do fabricante como COD comercial mediante confirmação.
- Reutilizar o campo de código de barras do fabricante quando já existente.
- Evitar duplicidades conforme os contratos de cadastro vigentes.
- Caso o produto já esteja cadastrado, oferecer acesso ao cadastro existente.
- Permitir cadastro manual quando a leitura falhar.
- Não salvar produtos automaticamente após a leitura.

## 4. ETAPA B — CADASTRO INTELIGENTE COM CONSULTA EXTERNA

Após reconhecer o código de barras, o Store&Connect poderá consultar uma base externa de produtos para obter informações cadastrais.

### Informações potencialmente recuperadas

- Nome comercial.
- Marca.
- Descrição.
- Categoria sugerida.
- Código de barras original.
- Peso ou volume.
- Unidade de apresentação.
- Imagem do produto, quando seu uso for autorizado.

### Informações preenchidas pelo lojista

- Preço de custo.
- Preço de venda.
- Quantidade em estoque.
- Estoque mínimo.
- Lotes e validade, quando aplicáveis.
- Dados comerciais específicos da loja.

Os dados externos deverão ser apresentados como sugestões editáveis e dependerão da confirmação do responsável antes de serem salvos.

Informações fiscais não deverão ser consideradas corretas automaticamente a partir de bases comerciais externas.

## 5. PRODUTOS COM VARIANTES

Integrar a funcionalidade à estrutura existente:

Produto → Variante → Lote.

Permitir a leitura individual do código de barras de cada variante, quando aplicável.

Exemplo:

Produto: Camiseta básica.

- Azul — P: código individual.
- Azul — M: código individual.
- Preta — P: código individual.
- Preta — M: código individual.

Não criar produtos pais duplicados ou associar variantes automaticamente sem confirmação.

Preservar o histórico permanente dos CODs e as regras comerciais já estabelecidas no F10.

## 6. CONSULTA A BASES EXTERNAS

Antes da implementação da Etapa B, avaliar fornecedores de informações de produtos.

Critérios obrigatórios:

- Cobertura de produtos brasileiros.
- Qualidade e atualização dos dados.
- Suporte a diferentes segmentos comerciais.
- Disponibilidade de imagens autorizadas.
- Limites de consultas.
- Custos por requisição.
- Planos gratuitos.
- Licenciamento comercial.
- Segurança das credenciais.
- Disponibilidade e tempo de resposta.

Priorizar soluções de baixo custo que não comprometam a sustentabilidade financeira do Store&Connect.

Nenhum fornecedor está definido nesta fase de planejamento.

## 7. CONTROLE DE CUSTOS E DESEMPENHO

Evitar consultas externas desnecessárias.

Priorizar a verificação do cadastro da própria loja antes de consultar um fornecedor externo.

Avaliar posteriormente mecanismos de reaproveitamento de informações públicas de produtos, respeitando licenciamento, validade dos dados e isolamento comercial entre lojas.

Não compartilhar preços, custos, estoques ou outros dados privados entre estabelecimentos.

Caso a consulta externa esteja indisponível, permitir que o cadastro manual prossiga normalmente.

Não tornar o cadastro de produtos dependente de um serviço externo.

## 8. DISPONIBILIDADE POR PLATAFORMA

### Android

- Leitura pela câmera.
- Consulta inteligente.
- Preenchimento assistido do cadastro.

### Web

- Digitação manual do código de barras.
- Leitura por dispositivos USB ou Bluetooth que funcionem como teclado, mediante validação.
- Consulta inteligente.
- Preenchimento assistido do cadastro.

A utilização da câmera do navegador poderá ser avaliada futuramente.

A matriz de promoção deverá garantir que todas as funcionalidades homologadas sejam contempladas nas respectivas plataformas.

## 9. SEGURANÇA E INTEGRIDADE

- Manter isolamento por loja, usuário e sessão.
- Preservar os controles de acesso existentes.
- Não expor credenciais privadas de fornecedores no aplicativo.
- Validar os conteúdos retornados pelo leitor e pelas consultas externas.
- Não abrir URLs ou executar conteúdos escaneados.
- Não alterar automaticamente preços, estoque ou dados fiscais.
- Exigir confirmação do usuário antes de salvar.
- Reutilizar os contratos comerciais existentes.

## 10. CRITÉRIOS DE HOMOLOGAÇÃO

Testar em HML:

- Leitura dos formatos autorizados.
- Cadastro de produto simples.
- Cadastro de variantes.
- Identificação de produto existente.
- Preservação de zeros à esquerda.
- Tratamento de duplicidades.
- Consulta externa bem-sucedida.
- Produto não encontrado.
- Informações externas incompletas.
- Falha de conexão.
- Cancelamento da operação.
- Cadastro manual alternativo.
- Isolamento entre lojas.
- Tempo de resposta e custo das consultas.

A promoção para PROD dependerá de homologação e autorização expressa do proprietário.

## 11. GOVERNANÇA E PLANEJAMENTO

PROD permanece como referência funcional.

HML permanece como ambiente de desenvolvimento e homologação.

A implementação deverá reutilizar as funcionalidades comprovadamente existentes no Store&Connect, sem reconstruções desnecessárias.

Esta funcionalidade não faz parte da versão Android 1.0.11 (55).

Não iniciar seu desenvolvimento durante a conclusão do F11.

A prioridade e a numeração definitiva da futura fase serão definidas pelo proprietário.

## 12. INSTRUÇÃO DOCUMENTAL PARA O CODEX

Registrar esta proposta na documentação oficial do Store&Connect, preferencialmente em:

docs/planejamento/CADASTRO_INTELIGENTE_PRODUTOS_CODIGO_BARRAS.md

Atualizar docs/codex/CURRENT_WORK.md com a referência à funcionalidade planejada.

Verificar previamente se existe documento equivalente, evitando duplicidade.

Incluir a documentação na próxima consolidação autorizada do GitHub.

Nesta etapa, realizar exclusivamente o registro documental.

Não implementar código, contratar APIs, alterar dependências, modificar Firebase, executar builds ou publicar versões.
