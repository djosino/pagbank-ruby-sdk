# Arquitetura

Plano para a 0.1.0 (já existem o transporte, os utilitários, o webhook, o Connect, os planos, os assinantes, as assinaturas, as faturas, os pagamentos, o estorno e a chave pública); o contrato está em [`ESPECIFICACAO.md`](ESPECIFICACAO.md).

```
lib/pagbank_sdk.rb
lib/pagbank_sdk/
  version.rb  configuration.rb  client.rb
  http.rb              # net/http, timeouts, max_retries = 0
  errors.rb            response_parser.rb
  transport.rb         # caminho único: filtro, HTTP, erros e gancho
  filter.rb            instrumentation.rb
  idempotency_key.rb   card.rb          status.rb
  record.rb            records/         # objetos de leitura
  pagination.rb        search_result.rb       subscription_result.rb  plan_result.rb
  resources/           # base, plans, customers, subscriptions, invoices, payments, public_keys
  webhook.rb           webhook/       # event, events, signature, public_key
  connect.rb
```

Fluxo: recurso → `Client#request` → `Transport` → `Http` → `ResponseParser` → registro ou
erro. O filtro e o gancho ficam em um único ponto (`Transport#call`), para nenhum endpoint escapar.
`Connect` usa o mesmo transporte e filtro, com host próprio.
