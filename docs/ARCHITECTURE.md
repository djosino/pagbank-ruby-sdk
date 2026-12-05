# Arquitetura

Proposta para a 0.1.0; o contrato está em [`ESPECIFICACAO.md`](ESPECIFICACAO.md).

```
lib/pagbank_sdk.rb
lib/pagbank_sdk/
  version.rb  configuration.rb  client.rb
  http.rb              # net/http, timeouts, max_retries = 0
  errors.rb            response_parser.rb
  filter.rb            instrumentation.rb
  idempotency_key.rb   card.rb          status.rb
  record.rb            records/         # objetos de leitura
  pagination.rb
  resources/           # plans, customers, subscriptions, invoices, payments, public_keys
  webhook.rb           webhook/signature.rb
  connect.rb
```

Fluxo: recurso → `Client#request` → `Http` → `ResponseParser` → registro ou erro. O filtro
e o gancho ficam em um único ponto (`Client#request`), para nenhum endpoint escapar.
`Connect` usa o mesmo transporte e filtro, com host próprio.
