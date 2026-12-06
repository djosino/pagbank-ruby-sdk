# pagbank-ruby-sdk

[![CI](https://github.com/djosino/pagbank-ruby-sdk/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/djosino/pagbank-ruby-sdk/actions/workflows/ci.yml)

SDK Ruby **não oficial** para a API de Pagamentos Recorrentes (Assinaturas) e o Connect do
PagBank, sem dependências de runtime além da stdlib.

> **Em construção.** Só parte dos endpoints existe e não há versão publicada no RubyGems:
> **não use em produção.**

## Escopo planejado para a 0.1.0

- Planos, assinantes, assinaturas, faturas, pagamentos e estorno total
- Chave pública para criptografia do cartão
- Chave de idempotência determinística
- Listagens completas, com erro em vez de resultado parcial
- Webhooks: leitura do evento e verificação da assinatura
- Connect: challenge e decifração
- Filtro de cartão e dados pessoais antes de qualquer registro

Fora do escopo: cupons, boleto, split, troca de plano, retentativa manual,
suspensão e reativação de assinatura, APIs de Pedidos e Checkout.

A interface e o comportamento esperados estão na
[especificação](docs/ESPECIFICACAO.md); a ordem de entrega, nos
[workflows](docs/WORKFLOWS.md). Há pontos da API ainda não confirmados, listados em
[pendências](docs/PENDENCIAS-PAGBANK.md); os marcados como bloqueantes impedem o release.

## Cliente

Já existem o cliente, o transporte, os erros, o filtro, a chave de idempotência, os objetos
de leitura, os status, a normalização do CVV, o webhook, o Connect, a criação de planos e
assinantes, a listagem e a busca de assinantes, a troca de cartão, a chave pública, as
assinaturas, as faturas, os pagamentos e o estorno.

```ruby
client = PagBankSDK::Client.new(
  token: ENV.fetch('PAGBANK_TOKEN'),
  environment: :sandbox, # em produção, informe base_url
  logger: Logger.new($stdout),
  on_request: ->(entry) { }, # já filtrado
)
```

Depois de `PagBankSDK::NetworkError` ou `PagBankSDK::ServerError` numa escrita, o resultado
é **desconhecido**: a operação pode ter sido efetivada. O mesmo vale para
`PagBankSDK::InvalidResponse` numa criação. A gem não repete requisições.

```ruby
PagBankSDK::IdempotencyKey.for(namespace_uuid, 'cancel', subscription_id) # 32 hex
PagBankSDK::Card.security_code('7') # => "007"; sem dígito levanta InvalidInput
```

## Planos, assinantes e chave pública

O payload é um `Hash` com os nomes da API, enviado como veio.

```ruby
client = PagBankSDK::Client.new(
  token: ENV.fetch('PAGBANK_TOKEN'), environment: :sandbox,
  idempotency_namespace: namespace_uuid, # necessário para `idempotency:` (partes)
)

public_key = client.public_keys.fetch # String, para cifrar o cartão no navegador
# client.public_keys.create cria uma chave: só chame quando quiser de fato

plan = client.plans.create(
  { name: 'Mensal', amount: { value: 4990, currency: 'BRL' } }, # centavos
)

card = {
  type: 'CREDIT_CARD',
  card: { encrypted: encrypted, security_code: PagBankSDK::Card.security_code(cvv) },
}
customer = client.customers.create(
  { name:, email:, tax_id:, phones:, billing_info: [card] },
  idempotency: [subscription_id, encrypted], # ou idempotency_key: 'chave pronta'
)

client.customers.update_billing_info( # o segundo argumento é o Array
  customer.id, [card], idempotency: [subscription_id, customer.id, encrypted],
)
```

- `security_code` precisa ser String de 3 ou 4 dígitos; outro valor (inclusive Integer)
  levanta `PagBankSDK::InvalidInput` antes da requisição. Use `Card.security_code`.
- Com `encrypted`, a documentação não permite outro dado de cartão além do
  `security_code`; a gem não confere, a API recusa.
- Recusa levanta `PagBankSDK::ValidationError`; `error.fields` traz os campos recusados
  (`address`, `phones`...), para a aplicação montar a mensagem.
- Qualquer 2xx na troca de cartão é sucesso; o `Customer` retornado pode vir vazio.
- Pontos ainda não confirmados no sandbox: P-2, P-7, P-8, P-15, P-17 e P-19 em
  [pendências](docs/PENDENCIAS-PAGBANK.md).

## Listar e buscar assinantes

```ruby
client.customers.all                     # Array com todos, ou erro
client.customers.each { |customer| }     # página a página; sem bloco, um Enumerator

result = client.customers.search(tax_id)
# ou pelo seu identificador (até 65 caracteres)
result = client.customers.search_by_reference_id(reference_id)
result.items # só uma página
result.total # result_set.total, ou nil
```

- `all` devolve a lista **inteira** ou levanta: `PagBankSDK::IncompleteListing` quando não
  dá para garantir que está completa, ou o erro da requisição que falhou.
- `each` entrega as páginas anteriores antes de levantar no mesmo ponto: não conclua
  ausência nem apague nada antes de ele terminar sem erro.
- **`search` não prova ausência**: devolve uma única página. Antes de criar um assinante,
  varra `customers.all`. A gem não compara `tax_id`; compare na sua aplicação.
- Resultado vazio é `items` vazio; falha da API levanta erro.
- O termo (CPF/CNPJ, nome ou e-mail) não vai ao `on_request` nem à mensagem de erro, e é
  apagado do que a API repetir, com qualquer tamanho. Um termo muito curto também mascara
  palavras soltas iguais a ele.
- Com mais de uma página, `all` e `each` releem as anteriores no fim e levantam se algo
  mudou: são quase o dobro de requisições. Isso reduz, mas não elimina, o risco de um
  registro alterado durante a leitura ficar de fora.
- O termo com acento no header e o filtro por `reference_id` ainda não foram confirmados
  ([P-6 e P-18](docs/PENDENCIAS-PAGBANK.md)). Prefira buscar pelo documento e compare
  `tax_id` ou `reference_id` do resultado antes de usar.
- O `reference_id` não é mascarado: não use dado pessoal nele.

## Assinaturas, faturas e estorno

```ruby
subscription = client.subscriptions.create(
  { reference_id:, plan: { id: plan.id }, customer: { id: customer.id },
    payment_method: [{ type: 'CREDIT_CARD', card: { security_code: cvv } }] },
  idempotency: [reference_id],
)

client.subscriptions.find(subscription.id)
client.subscriptions.all                      # lista inteira, ou erro; há também `each`
invoices = client.subscriptions.invoices(subscription.id)
payments = client.invoices.payments(invoices.first.id)

client.payments.refund( # só estorno total, em centavos
  payment_id, { amount: { value: 4990, currency: 'BRL' } },
  idempotency: ['refund', payment_id],
)

client.subscriptions.cancel(subscription.id, idempotency: ['cancel', subscription.id])
```

- **O cancelamento é irreversível**: a assinatura não pode ser reativada.
- Qualquer 2xx no cancelamento e no estorno é sucesso; o objeto retornado pode vir vazio.
- Depois de `NetworkError` ou `ServerError` ao criar uma assinatura, **reconcilie pelo
  `reference_id` antes de tentar de novo**:
  `client.subscriptions.all.select { |s| s.reference_id == reference_id }`. Use um
  `reference_id` único e sem dado pessoal. O mesmo vale para `InvalidResponse`.
- A documentação dá validade de 48 h às chaves de cancelamento e estorno: depois disso,
  não conte com elas para evitar repetição.
- `security_code`, quando informado, precisa ser String de 3 ou 4 dígitos.
- Escolher o pagamento a estornar e guardar o histórico é da aplicação.
- Ainda não confirmados: P-2, P-5, P-12 e P-20 em
  [pendências](docs/PENDENCIAS-PAGBANK.md).

## Webhook

Verifique a assinatura sobre o corpo **cru**, antes de qualquer parse.

```ruby
public_key = PagBankSDK::Webhook.fetch_public_key(
  token: ENV.fetch('PAGBANK_TOKEN'), environment: :sandbox, # em produção, base_url
)
signature = request.headers['x-payload-signature']
raw_body = request.raw_post

if PagBankSDK::Webhook.valid_signature?(raw_body, signature, public_key)
  event = PagBankSDK::Webhook.parse(raw_body) # JSON inválido levanta InvalidResponse
  event.resource_id # resource.id
  event.initial_payment_approved? # subscription.initial sozinho não confirma pagamento
end
```

A assinatura segue a documentação e ainda não foi observada em Assinaturas (P-10); o
caminho do pagamento usado por `initial_payment_approved?` também falta confirmar (P-16).
`event.resource` tem dado pessoal e de cartão: não registre sem filtrar.

## Connect

```ruby
private_key = ENV.fetch('PAGBANK_PRIVATE_KEY') # PEM RSA sem senha, 2048 bits ou mais
PagBankSDK::Connect.public_key_for(private_key) # PEM público a publicar

connect = PagBankSDK::Connect.new(
  token: ENV.fetch('PAGBANK_TOKEN'), private_key:, environment: :sandbox,
  client_id: nil, client_secret: nil, # enviados só quando informados
)
result = connect.challenge # => access_token e challenge decifrado
```

O token dura pouco (o guia diz 30 segundos): use logo, a gem não faz cache. Guardar a chave
privada e expor a rota da chave pública são responsabilidade da aplicação
([guia](https://developer.pagbank.com.br/docs/connect-challenge)). O uso do resultado na
chamada seguinte ainda não foi confirmado ([pendência P-11](docs/PENDENCIAS-PAGBANK.md)).

Os hosts são fixos: `environment: :sandbox` usa `sandbox.api.pagseguro.com` e
`:production` usa `api.pagseguro.com`; `base_url` sobrescreve.

`client_id` e `client_secret`, quando informados, não podem ser vazios nem ter espaço ou
quebra de linha (ao ler de arquivo, use `strip` na aplicação).

## Requisitos

Ruby 3.3 ou mais novo.

## Desenvolvimento

```sh
bin/setup   # bundle install e ativa os hooks do Git
just        # testes
just ci     # lint, testes, auditoria e build
```

A `main` é protegida: toda mudança entra por pull request com o CI verde. O fluxo e o
formato dos commits estão em [CONTRIBUTING.md](CONTRIBUTING.md).

## Documentação

- [Índice](docs/README.md)
- [Boas práticas de integração](docs/BOAS-PRATICAS.md)
- [Referências do PagBank](docs/REFERENCIAS.md)
- [Changelog](CHANGELOG.md)

## Segurança

Não abra issue pública para vulnerabilidade: siga a [política de segurança](SECURITY.md).

## Licença

[MIT](LICENSE).
