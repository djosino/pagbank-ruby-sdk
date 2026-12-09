# pagbank-ruby-sdk

[![CI](https://github.com/djosino/pagbank-ruby-sdk/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/djosino/pagbank-ruby-sdk/actions/workflows/ci.yml)

SDK Ruby **não oficial** para a API de Pagamentos Recorrentes (Assinaturas) e o Connect do
PagBank, sem dependências de runtime além da stdlib.

> **Ainda sem versão publicada no RubyGems.** Parte do comportamento segue só a
> documentação e não foi confirmada: leia [O que não foi confirmado](#o-que-não-foi-confirmado)
> antes de usar com dinheiro de verdade.

## O que a gem faz

- Planos, assinantes, assinaturas, faturas, pagamentos e estorno total
- Chave pública para criptografia do cartão
- Chave de idempotência determinística
- Listagens completas, com erro em vez de resultado parcial
- Webhooks: leitura do evento e verificação da assinatura
- Connect: challenge e decifração
- Filtro de cartão e dados pessoais antes de qualquer registro

Fora do escopo: cupons, boleto, split, troca de plano, retentativa manual,
suspensão e reativação de assinatura, APIs de Pedidos e Checkout.

A interface completa está na [especificação](docs/ESPECIFICACAO.md).

## Instalação

Ruby 3.3 ou mais novo, sem dependências de runtime. Enquanto não houver versão publicada,
instale pelo repositório e fixe o commit:

```ruby
# Gemfile
gem 'pagbank-ruby-sdk', git: 'https://github.com/djosino/pagbank-ruby-sdk',
  ref: 'commit que você revisou', require: 'pagbank_sdk'
```

## Cliente

```ruby
require 'logger'
require 'pagbank_sdk'

client = PagBankSDK::Client.new(
  token: ENV.fetch('PAGBANK_TOKEN'),
  environment: :sandbox, # ou :production
  idempotency_namespace: ENV.fetch('PAGBANK_NAMESPACE'), # UUID seu; para `idempotency:`
  open_timeout: 5, read_timeout: 30, write_timeout: 10,
  logger: Logger.new($stdout), # só recebe avisos de falha do on_request
  on_request: ->(entry) { }, # veja Observabilidade
)
```

Não há ambiente padrão. `:sandbox` usa `sandbox.api.assinaturas.pagseguro.com`;
`:production` usa `api.assinaturas.pagseguro.com`, o host que a página de
[criptografia](https://developer.pagbank.com.br/docs/criptografia-e-chave-publica) indica
para produção (a página de ambientes não lista Assinaturas; P-1). `base_url` (só `https`)
sobrescreve o ambiente.
Um cliente não guarda estado e pode ser compartilhado entre threads.

## Idempotência

Escritas aceitam `idempotency:` (partes; a gem deriva a chave) **ou** `idempotency_key:`
(chave pronta, só alfanumérica, até 200 caracteres; 64 no cancelamento). Uma das duas é
obrigatória, exceto em `plans.create` e `plans.create_or_find`. `public_keys.create` não
aceita chave.

```ruby
PagBankSDK::IdempotencyKey.for(namespace_uuid, 'cancel', subscription_id) # 32 hex
```

Use partes que definem a operação. Chave nova para a mesma operação é cobrança em dobro.

**Não conte com a chave para o PagBank deduplicar.** No sandbox, repetir a mesma chave e o
mesmo corpo criou um segundo plano em `POST /plans` e uma segunda assinatura em
`POST /subscriptions` (D-9). Em assinantes, estorno e cancelamento a repetição foi recusada
por regra de negócio (`tax_id` repetido, já estornado, status final), não por a chave ser
reconhecida. O `reference_id` também não é único. **Reconcilie antes de repetir uma
escrita.** Para planos e assinaturas, a gem reconcilia por `plans.create_or_find` e
`subscriptions.create_or_find`.

## Erros

Todos descendem de `PagBankSDK::Error`, com `status`, `body` (filtrado), `errors` e
`fields`.

| Erro | Quando |
|---|---|
| `NetworkError` (`timeout?`) | timeout, DNS, conexão, TLS |
| `ValidationError` | 400, 406, 415 |
| `Unauthorized` | 401, 403 |
| `NotFound` | 404 |
| `Conflict` | 409 |
| `Unprocessable` | 422, fora da documentação; visto ao criar assinatura em plano `INACTIVE` |
| `ServerError` | 5xx |
| `InvalidResponse` | 2xx ilegível ou sem o campo esperado |
| `InvalidInput` | valor recusado pela gem antes da requisição |
| `IncompleteListing` | não dá para garantir que a lista está completa |
| `AmbiguousMatch` (`ids`) | base das duas abaixo: `create_or_find` não sabe qual objeto existente é o pedido; nada foi criado |
| `AmbiguousSubscription` (`ids`) | `subscriptions.create_or_find` achou mais de uma assinatura com o `reference_id`, ou a única é de outro assinante |
| `AmbiguousPlan` (`ids`) | `plans.create_or_find` achou mais de um plano com o `reference_id`, ou o único tem outro `amount.value` ou `interval` |

Argumento de programação errado (id vazio, payload de outro tipo, chave ausente) levanta
`ArgumentError`.

Depois de `NetworkError` ou `ServerError` numa escrita, o resultado é **desconhecido**:
a operação pode ter sido efetivada. O mesmo vale para `InvalidResponse` numa criação. A
gem não repete requisições; reconcilie antes de tentar de novo. No sandbox, uma criação de
assinante com cartão terminou em `NetworkError` com `read_timeout` de 10 s e o assinante
**foi criado**. Por isso o `read_timeout` padrão do `Client` é 30 s; quem o reduz aceita
mais desfechos desconhecidos.

## Planos, assinantes e chave pública

O payload é um `Hash` com os nomes da API, enviado como veio.

```ruby
public_key = client.public_keys.fetch # String; o cartão é cifrado no navegador com
# PagSeguro.encryptCard (script oficial do PagBank). A gem não cifra.
# client.public_keys.create cria uma chave: só chame quando quiser de fato

plan = client.plans.create(
  { name: 'Mensal', amount: { value: 4990, currency: 'BRL' } }, # centavos
)

PagBankSDK::Card.security_code('7') # => "007"; sem dígito levanta InvalidInput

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

### Repetir a criação de um plano

`plans.create` também pode duplicar: no sandbox, a mesma chave e o mesmo corpo criaram três
planos, e plano não se exclui, só se inativa (D-9). Depois de `NetworkError`, `ServerError`
ou `InvalidResponse`, **não repita `create`**: use `create_or_find`.

```ruby
payload = { reference_id: 'plano-mensal', name: 'Mensal',
            amount: { value: 4990, currency: 'BRL' },
            interval: { unit: 'MONTH', length: 1 } }

begin
  plan = client.plans.create(payload)
rescue PagBankSDK::NetworkError, PagBankSDK::ServerError, PagBankSDK::InvalidResponse
  result = client.plans.create_or_find(payload)
  plan = result.plan
  result.created? # false: já existia e nada foi enviado
  plan.status     # confira: um plano INACTIVE também é devolvido
end
```

- `create_or_find` exige `reference_id` (String não vazia, até 65 caracteres) e
  `amount.value` inteiro no payload. Pede os planos filtrados por `reference_id` (todas as
  páginas) e compara o `reference_id` por igualdade exata, com qualquer status: o filtro
  casa por **trecho** e diferencia maiúsculas.
- Nenhum achado: cria, com a mesma chave (se houver). Um, com o mesmo `amount.value` e o
  mesmo `interval` (`unit` e `length`): devolve o existente com `created?` falso, sem
  `POST`. Um com outro valor ou outro `interval`, ou mais de um:
  `PagBankSDK::AmbiguousPlan` (`error.ids`), sem `POST`. O `name` não é conferido.
- `interval` omitido, ou sem `unit` ou `length`, é comparado com `MONTH` e 1, os padrões da
  página `criar-plano` (P-24, ainda não conferido no sandbox).
- **Plano `INACTIVE` conta como existente**: assinatura nele levanta
  `PagBankSDK::Unprocessable` (422 `inactivated_plan`); confira `plan.status`. Reative
  com `PUT /plans/{id}` (`status: ACTIVE`; a gem ainda não tem esse método) ou use outro
  `reference_id`.
- O `POST /plans` aceita só letras, dígitos, `-` e `_` no `reference_id` (diferente das
  assinaturas, recusa `.`). A gem não confere: com outro caractere, o filtro volta vazio e
  o `POST` levanta `ValidationError` sem criar.
- Plano sem `reference_id`, ou cujo `reference_id` foi trocado por `PUT`, não é achado.
- Valem os mesmos limites das assinaturas (abaixo): listagem incompleta levanta
  `IncompleteListing` sem criar, a gem não repete requisição, **chamadas simultâneas** com o
  mesmo `reference_id` podem criar duas vezes (no sandbox, 4 threads criaram 4 planos) e
  produção não foi testada (P-21, P-22).

## Listar e buscar assinantes

```ruby
client.customers.all                     # Array com todos, ou erro
client.customers.each { |customer| }     # página a página; sem bloco, um Enumerator

result = client.customers.search(tax_id)
# ou pelo seu identificador (até 65 caracteres)
result = client.customers.search_by_reference_id(reference_id)
result.items # só uma página
result.total # search: result_set.total, ou nil; search_by_reference_id: sempre nil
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
- No sandbox, `q` combina com parte do nome, ignora caixa e aceita `offset`/`limit`; o
  filtro por `reference_id` funciona, mas o `result_set.total` conta **todos** os
  assinantes, não os encontrados (D-8). Por isso `search_by_reference_id` devolve `total`
  sempre `nil`: conte `items`.
- O sandbox não acha o assinante quando o termo leva acento (`José`), mas acha sem ele
  (`Jose`) (D-10). `search` remove as marcas de acento do termo antes de enviar; o termo
  digitado e o enviado são apagados do `on_request` e dos erros. Compare `tax_id` ou
  `reference_id` do resultado.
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
- Depois de `NetworkError`, `ServerError` ou `InvalidResponse` ao criar uma assinatura,
  **não repita `create`**: use `create_or_find`, que lista todas as assinaturas e só cria
  se nenhuma tiver o `reference_id` (veja abaixo). O PagBank não impede dois
  `reference_id` iguais e, no sandbox, a mesma chave de idempotência também criou duas
  assinaturas (D-9).
- Plano `INACTIVE`: o `POST` levanta `PagBankSDK::Unprocessable` (422), com `error`
  `inactivated_plan` em `error.errors` e `fields` vazio. Nada foi criado (sandbox,
  2026-12-06): é recusa, não resultado desconhecido, então não reconcilie nem repita.
  Reative o plano ou use outro. O 422 não está na documentação do PagBank; em outro
  endpoint, a gem levanta a mesma classe, mas não se sabe o que ele quer dizer.

  ```ruby
  rescue PagBankSDK::Unprocessable => e
    e.errors.any? { |m| m['error'] == 'inactivated_plan' } # plano inativo
  ```
- A documentação dá validade de 48 h às chaves de cancelamento e estorno: depois disso,
  não conte com elas para evitar repetição.
- `security_code`, quando informado, precisa ser String de 3 ou 4 dígitos.
- Escolher o pagamento a estornar e guardar o histórico é da aplicação.

### Repetir a criação de uma assinatura

```ruby
payload = { reference_id:, plan: { id: plan.id }, customer: { id: customer.id },
            payment_method: [{ type: 'CREDIT_CARD', card: { security_code: cvv } }] }

begin
  subscription = client.subscriptions.create(payload, idempotency: [reference_id])
rescue PagBankSDK::NetworkError, PagBankSDK::ServerError, PagBankSDK::InvalidResponse
  # o resultado é desconhecido: ela pode ter sido criada
  result = client.subscriptions.create_or_find(payload, idempotency: [reference_id])
  subscription = result.subscription
  result.created? # false: já existia e nada foi enviado
end
```

- `create_or_find` exige `reference_id` e `customer.id` no payload. Pede ao PagBank as
  assinaturas filtradas por `reference_id` (todas as páginas) e compara o `reference_id`
  por igualdade exata, com qualquer status: o filtro casa por **trecho** e diferencia
  maiúsculas, então a gem ignora o que não for igual. Uma
  `CANCELED` com o mesmo `reference_id` também conta, então use um `reference_id` novo
  para uma nova assinatura do mesmo assinante, ou `create`.
- Nenhuma achada: cria, com a mesma chave. Uma, do mesmo `customer.id`: devolve a
  existente com `created?` falso, sem `POST`. Uma de outro assinante, ou mais de uma:
  `PagBankSDK::AmbiguousSubscription` (`error.ids`), sem `POST`; quem decide é você.
- Listagem que não dá para completar levanta `IncompleteListing` e nada é criado. A gem
  não repete requisição: se a própria `create_or_find` falhar, o resultado volta a ser
  desconhecido e você a chama de novo. Se nenhuma for achada e o plano estiver
  `INACTIVE`, o `POST` levanta `Unprocessable` e chamar de novo dá o mesmo erro.
- **Não protege chamadas simultâneas** com o mesmo `reference_id`: as duas listagens veem
  zero e as duas criam. Serialize por `reference_id` (lock, fila ou índice único no seu
  banco).
- O PagBank recusa `reference_id` com espaço, acento ou símbolos como `:`, `/`, `+`, `&` e
  `#`, tanto na criação quanto no filtro (400, nada é criado); `.`, `_` e `-` passam.
- Custa uma listagem filtrada por chamada, normalmente uma requisição: use no caminho de
  retentativa. No sandbox o filtro trouxe, para cada `reference_id`, as mesmas assinaturas
  da listagem completa (P-22); a página oficial descreve o parâmetro como destinado a dados
  importados e produção não foi testada.
- No sandbox, uma assinatura criada enquanto a gem desistia por timeout já aparecia na
  listagem seguinte (P-21). Produção não foi testada; se a listagem demorar a mostrá-la, o
  mesmo risco de duplicar vale.
- Use `reference_id` único e sem dado pessoal: ele não é mascarado.

## Webhook

A notificação vem assinada no header `x-payload-signature`. Verifique sobre o corpo
**cru**, antes de qualquer parse
([guia](https://developer.pagbank.com.br/reference/validacao-de-autenticidade)).

### Guarde a chave pública

A gem não faz cache: `fetch_public_key` faz uma requisição a cada chamada. Guarde a chave
e só busque de novo quando uma assinatura não conferir (a chave pode ter sido renovada).
O exemplo guarda na memória do processo, sem depender de framework; com vários processos
ou servidores, troque `@key` por um armazenamento compartilhado.

```ruby
class WebhookAuthenticator
  REFRESH_INTERVAL = 300 # segundos; sugestão desta gem

  def initialize(token:, environment: :sandbox, base_url: nil)
    @fetch = -> { PagBankSDK::Webhook.fetch_public_key(token:, environment:, base_url:) }
    @mutex = Mutex.new
    @key = nil
    @refreshed_at = nil
  end

  def authentic?(raw_body, signature)
    return false if signature.to_s.strip.empty?
    return true if PagBankSDK::Webhook.valid_signature?(raw_body, signature, current_key)

    # No máximo uma nova busca por intervalo: assinatura falsa não pode virar uma
    # chamada ao PagBank por notificação.
    key = refreshed_key
    !key.nil? && PagBankSDK::Webhook.valid_signature?(raw_body, signature, key)
  end

  private

  def current_key
    @mutex.synchronize { @key ||= fetch_and_store }
  end

  def refreshed_key
    @mutex.synchronize do
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      return if @refreshed_at && now - @refreshed_at < REFRESH_INTERVAL

      @refreshed_at = now
      fetch_and_store
    end
  end

  # Só guarda o que veio com sucesso. Falha na busca levanta erro e nunca vira
  # assinatura aceita; a chave anterior continua guardada.
  def fetch_and_store
    @key = @fetch.call
  end
end
```

O host de produção da chave não está documentado: informe `base_url`.

### Trate a assinatura inválida

```ruby
AUTHENTICATOR = WebhookAuthenticator.new(token: ENV.fetch('PAGBANK_TOKEN'))

# Em Rack, Rails, Sinatra... o essencial é o corpo cru e o header.
def handle_webhook(raw_body, signature) # devolve o status HTTP da resposta
  unless AUTHENTICATOR.authentic?(raw_body, signature)
    warn('PagBank webhook: invalid signature') # sem o corpo
    return 401
  end

  event = PagBankSDK::Webhook.parse(raw_body) # JSON inválido levanta InvalidResponse
  # grave e processe de forma idempotente
  204
end
# Rails: raw_body = request.raw_post; signature = request.headers['x-payload-signature']
```

- `valid_signature?` devolve `false`, sem exceção, para header vazio, Base64 inválido ou
  chave ilegível. Com várias assinaturas no header, basta uma válida.
- Sem assinatura válida: não processe, não atualize nada, registre sem o corpo e responda
  erro de autenticação.
- Se não houver chave em cache e a busca falhar, o erro sobe: a notificação não é
  processada.
- No sandbox (2026-12-08), toda notificação de Assinaturas chegou com o header, uma
  assinatura só, válida com a chave de `fetch_public_key` sobre o corpo cru. Produção não
  foi testada (P-10): proteja a rota também com HTTP Basic.
- As notificações podem chegar fora da ordem dos eventos: no sandbox, a troca de cartão
  foi entregue depois do `subscription.initial` da assinatura criada em seguida.

### Leia o evento

```ruby
event.event       # "subscription.recurrence"; constantes em PagBankSDK::Webhook::Events
event.resource_id # resource.id, não o id do topo
event.reference_id
event.customer_id
event.initial_payment_approved? # subscription.initial sozinho não confirma pagamento
```

`initial_payment_approved?` lê `resource.current_invoice.payments[].status`, caminho que a
documentação não mostra e que o sandbox enviou (P-16): `ACTIVE` com `APPROVED` na primeira
cobrança aprovada, `OVERDUE` com `DENIED` na negada, ambas como `subscription.initial`.
A cobrança negada é tentada de novo pelo PagBank: no sandbox, a retentativa da primeira
cobrança chegou outra vez como `subscription.initial`, e a recorrência negada como
`subscription.recurrence` com `resource.status` `OVERDUE` e
`current_invoice.payments[].status` `DENIED` (a gem não tem leitor para ela). Trate o
mesmo evento da mesma assinatura mais de uma vez.
`event.env` veio `"sandbox"` (a documentação mostra `"qa"`). `event.resource` e
`event.to_h` têm dado pessoal e de cartão: não registre sem filtrar.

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
privada, expor a rota da chave pública e cadastrar a URL dela no PagBank (no sandbox, por
formulário; em produção, em Vendas > Integrações) são responsabilidade da aplicação
([guia](https://developer.pagbank.com.br/docs/connect-challenge)). Sem a URL cadastrada
para a conta, `challenge` levanta `PagBankSDK::NotFound` com `41013 not_found_url` na
mensagem (observado no sandbox).

A chamada seguinte é da aplicação: `POST /certificates` com `result.access_token` como
Bearer e `result.challenge` no header `X_CHALLENGE`
([referência](https://developer.pagbank.com.br/reference/criar-certificado-digital)).
Criar um certificado invalida o anterior. Os campos da resposta e a validade real ainda não
foram observados ([pendência P-11](docs/PENDENCIAS-PAGBANK.md)).

Os hosts são fixos: `environment: :sandbox` usa `sandbox.api.pagseguro.com` e
`:production` usa `api.pagseguro.com`; `base_url` sobrescreve.

`client_id` e `client_secret`, quando informados, não podem ser vazios nem ter espaço ou
quebra de linha (ao ler de arquivo, use `strip` na aplicação).

## Observabilidade

`on_request` é chamado uma vez por requisição do `Client` e do `Connect`, inclusive em
falha (`fetch_public_key` não tem gancho):

```ruby
{ service:, method:, endpoint:, path:, request_payload:, response_status:, response_body:,
  error_message:, idempotency_key:, context: }
```

`endpoint` é o caminho modelo (`/subscriptions/{id}/cancel`) e `path` o real, sem query.
Exceção no gancho vira `logger.warn` e não sobe.

## Dados sensíveis

A gem mascara cartão, CVV, credenciais e dado pessoal em `request_payload`,
`response_body`, `error_message` e nas exceções. O que fica **por sua conta**:

- `context` é devolvido como veio: não ponha dado pessoal nele.
- `reference_id` e ids não são mascarados: não use dado pessoal neles.
- `to_h` e os leitores dos objetos (`customer.email`, `event.resource`) devolvem o dado
  cru; só o `inspect` é seguro.
- O resultado do `Connect#challenge` traz as credenciais: não as registre.
- Payloads e variáveis da sua aplicação não passam pelo filtro: no Rails, configure
  `filter_parameters` e o coletor de erros.
- O filtro conhece nomes de campo. Dado pessoal em campo de texto livre só é apagado
  quando repete um valor sensível enviado, ou, em `error_messages[].description`, quando
  parece e-mail ou número longo.

Mais em [boas práticas](docs/BOAS-PRATICAS.md).

## O que não foi confirmado

Segue a documentação oficial, sem prova por requisição. Detalhes em
[pendências](docs/PENDENCIAS-PAGBANK.md).

| Área | Em aberto | Pendências |
|---|---|---|
| Produção | host de Assinaturas em requisição real; campos de faturas e assinaturas | P-1, P-5, P-20 |
| Chave pública | se `public_keys.create` rotaciona e é aceito sem corpo | P-8, P-15 |
| Busca | teto de `limit` | P-3 |
| Webhook | host de produção da chave; notificação em produção | P-10 |
| Connect | campos da resposta com challenge emitido; validade real | P-11 |
| Conta | a API é só para pessoa jurídica | P-14 |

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
