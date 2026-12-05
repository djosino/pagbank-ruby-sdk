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

**Como aplicar**: CPFs só os de `spec/support/synthetic_data.rb`; fixtures nascem dos exemplos da documentação, com dados sintéticos.

**Como verificar**: `spec/conventions/data_spec.rb` falha com CPF fora da lista em qualquer arquivo versionado; nome e telefone são revisão manual.

### Mantenha a cobertura mínima

**Por quê**: o SDK é a camada de integração; lacuna de teste vira falha em produção.

**Como aplicar**: 95% de linhas e 85% de ramos.

**Como verificar**: SimpleCov falha a suíte abaixo do mínimo; relatório no artefato `coverage-ruby-*` do CI.
