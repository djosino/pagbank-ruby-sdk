# Testes

### Rode toda spec sem rede

**Por quê**: teste que depende da API do PagBank é lento, instável e pode tocar dados reais.

**Como aplicar**: o `spec_helper.rb` chama `WebMock.disable_net_connect!`; stube cada requisição.

**Como verificar**: `spec/pagbank_sdk_spec.rb` prova que uma requisição sem stub falha.

### Use valores literais da fonte nas expectativas

**Por quê**: teste que monta o esperado com a própria implementação sempre passa e não prova nada.

**Como aplicar**: copie o valor do exemplo da documentação para a spec e cite a URL no `describe` ou em comentário.

**Como verificar**: revisão do PR pede o valor literal e a referência.

### Use apenas dados sintéticos

**Por quê**: CPF, nome ou telefone reais versionados vazam dado pessoal para o Git.

**Como aplicar**: CPFs só os de `spec/support/synthetic_data.rb`; fixtures nascem dos exemplos da documentação, com dados sintéticos. Fixture tirada de uma captura do sandbox (como as de `spec/fixtures/webhook/`, issue #58) mantém chaves, ordem e tipos e troca ids por `SUBS_00000000-0000-0000-0000-000000000001` (mesmo prefixo, contador no fim), nome por `Fulano de Teste`, e-mail por `@example.com` e `reference_id` por um valor fictício; a captura crua fica fora do repositório.

**Como verificar**: `spec/conventions/data_spec.rb` falha com CPF fora da lista e com id no formato do PagBank (`SUBS_`, `CUST_`, `CARD_`...) com mais de dois dígitos distintos, em qualquer arquivo versionado; nome e telefone são revisão manual.

### Mantenha a cobertura mínima

**Por quê**: o SDK é a camada de integração; lacuna de teste vira falha em produção.

**Como aplicar**: 95% de linhas e 85% de ramos.

**Como verificar**: SimpleCov falha a suíte abaixo do mínimo; relatório no artefato `coverage-ruby-*` do CI.

### Não escreva vetor de idempotência ao lado de "key"

**Por quê**: o job `security` quebrou no W3: o gitleaks lê um vetor de 32 hex ao lado de uma palavra com `key` como credencial, e varre cada commit do PR, então um commit de correção não limpa.

**Como aplicar**: guarde o vetor literal em uma variável sem `key`, `token` ou `secret` no nome (`vector`) e use a variável no header.

**Como verificar**: job `security` do CI; não há spec local.

### Prove o critério pelo comportamento da gem, não pelo preparo da spec

**Por quê**: no W3, o critério "`security_code` enviado como String" foi dado como atendido por uma spec que convertia o valor com `Card.security_code` antes de chamar a gem; um Integer passava sem erro.

**Como aplicar**: a spec de uma garantia entrega à gem a entrada errada e confere a recusa. Critério que conflita com a especificação é perguntado ao dono, não escolhido em silêncio.

**Como verificar**: `spec/pagbank_sdk/resources/customers_spec.rb`, grupo `security_code`; no resto, revisão do PR.
