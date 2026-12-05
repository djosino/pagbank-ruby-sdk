# pagbank-ruby-sdk

[![CI](https://github.com/djosino/pagbank-ruby-sdk/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/djosino/pagbank-ruby-sdk/actions/workflows/ci.yml)

SDK Ruby **não oficial** para a API de Pagamentos Recorrentes (Assinaturas) e o Connect do
PagBank, sem dependências de runtime além da stdlib.

> **Em construção.** O repositório tem o harness e a especificação. Ainda não há endpoint
> implementado nem versão publicada no RubyGems: **não use em produção.**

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
de leitura, os status, a normalização do CVV, o webhook e o Connect; os endpoints de
recorrência ainda não.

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
