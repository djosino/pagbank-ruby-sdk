# Especificação técnica da pagbank-ruby-sdk 0.1.0

SDK Ruby não oficial para Pagamentos Recorrentes (Assinaturas), webhooks e Connect do
PagBank. Fontes em [`REFERENCIAS.md`](REFERENCIAS.md); o que não está confirmado está em
[`PENDENCIAS-PAGBANK.md`](PENDENCIAS-PAGBANK.md) (itens `P-n` citados abaixo).

## 1. Escopo

Regra de bolso: **muda quando o PagBank muda → gem; muda quando o negócio muda → aplicação que usa a gem.**

| Gem | Aplicação que usa a gem |
|---|---|
| Transporte HTTP, timeouts, base URL | De onde vêm token e URL (credentials) |
| `Authorization`, `idempotency-key` e geração da chave | Namespace UUID e partes que compõem a chave |
| Corpo JSON, parsing das respostas, paginação | Persistência, estado da assinatura |
| Erros tipados | Mensagens ao operador e ao cliente |
| Filtro de cartão e dado pessoal antes do gancho | Gravação do log |
| Parser e verificação de assinatura do webhook | Endpoint, Basic Auth, log cru, ações por evento |
| Challenge do Connect, decifração, chave pública derivada | Guarda da chave privada e rota pública |
| Normalização do CVV | Validação do cadastro |

Fora do escopo da 0.1.0: cupons, boleto, split, troca de plano, retentativa manual,
suspender/ativar assinatura, APIs de Pedidos e Checkout.

## 2. Requisitos

- Ruby >= 3.3; CI em 3.3, 3.4 e estável (inclui 4.0).
- Zero dependência de runtime. `require` permitido: `date`, `digest`, `digest/sha1`, `json`,
  `net/http`, `openssl`, `securerandom`, `time`, `timeout`, `uri` (`Set` não precisa). Base64 com `pack('m0')` / `unpack1('m0')` (`base64` é gem).
- UUID v5 implementado com `Digest::SHA1` (`Digest::UUID` é do ActiveSupport).
- Sem estado global; um cliente por ambiente; seguro para uso concorrente (uma conexão por
  requisição ou protegida).
- Versão só em `REVISION`.

## 3. Cliente

```ruby
client = PagBankSDK::Client.new(
  token: '...',                  # obrigatório, não vazio
  environment: nil,              # :sandbox ou :production; sem padrão
  base_url: nil,                 # alternativa a environment
  idempotency_namespace: nil,    # UUID do consumidor
  open_timeout: 5, read_timeout: 30, write_timeout: 10,
  logger: nil,                   # qualquer objeto com #warn
  on_request: nil,               # ->(entry) { }
)
```

- Exige `environment` **ou** `base_url`: nunca cair no sandbox em silêncio. Sem nenhum,
  `ArgumentError`.
- Sandbox: `https://sandbox.api.assinaturas.pagseguro.com`. Produção:
  `https://api.assinaturas.pagseguro.com`, da página `criptografia-e-chave-publica`, por
  decisão do mantenedor (P-1); ainda não observada em requisição.
- `base_url` precisa ser `https`, sem usuário, query ou fragmento; quando informada, vale
  no lugar de `environment`.
- As duas regras (um de `environment`/`base_url`, sem padrão; só `https`) valem também para
  `Connect.new` e `Webhook.fetch_public_key`.
- `#inspect` não mostra o token.

## 4. Transporte

- Headers: `Authorization: Bearer <token>`, `Accept: application/json`,
  `Content-Type: application/json` quando há corpo.
- TLS com verificação de certificado ligada, sem opção para desligar.
- `max_retries = 0` e sem retry próprio; não seguir redirect.
- Timeout e erro de conexão viram `NetworkError` (`Net::ReadTimeout` vira `timeout?`
  verdadeiro). O `read_timeout` padrão do `Client` é 30 s: no sandbox uma escrita levou de
  3 a 10 s e um timeout curto transforma sucesso em desfecho desconhecido. `Connect` e a
  chave do webhook seguem com 10 s.
- Todo 2xx é sucesso (`criar-assinatura` documenta 200; não exigir 201).
- `InvalidResponse` por corpo ilegível ou sem o campo esperado vale **só** para criações
  (`plans`, `customers`, `subscriptions`: exigem `id`; `public_keys.create`: exige
  `public_key`), leituras e o Connect.
- `subscriptions.cancel`, `payments.refund` e `customers.update_billing_info`: **qualquer
  2xx é sucesso**, inclusive corpo vazio, `{}` ou ilegível (o retorno traz o que houver).
  A operação já aconteceu no PagBank; levantar faria o consumidor registrar o contrário.
- Numa criação, `InvalidResponse` depois de 2xx significa "possivelmente efetivada".

## 5. Endpoints

| Método e caminho | Método Ruby | Idempotência | Observação |
|---|---|---|---|
| `POST /plans` | `plans.create(payload)` | opcional | `name` e `amount {value, currency}` obrigatórios; `reference_id` opcional e **não único**; repetir o `POST` duplica o plano (D-9): para repetir, `plans.create_or_find` |
| `GET /plans` + `POST /plans` | `plans.create_or_find(payload)` | opcional | lista os que o filtro `reference_id` devolve, todas as páginas (§7), e cria só se nenhum tiver o `reference_id`; devolve `PlanResult(plan, created?)`; veja abaixo |
| `POST /customers` | `customers.create(payload)` | sim | `billing_info[].card.encrypted`; com `encrypted`, nenhum outro dado de cartão além do `security_code` (aceito no sandbox) |
| `PUT /customers/{id}/billing_info` | `customers.update_billing_info(id, items)` | sim | corpo é o **array** |
| `GET /customers` | `customers.each` / `.all` | não | `offset` (número da página), `limit`; chave `customers`, `result_set.total` |
| `GET /customers` com `q` | `customers.search(term, offset: nil, limit: nil)` | não | uma página, `SearchResult(items, total)`; `q` vai no header, como documentado, sem as marcas de acento (D-10); `offset` é o número da página |
| `GET /customers` com `reference_id` | `customers.search_by_reference_id(reference_id, offset: nil, limit: nil)` | não | uma página, `SearchResult`; query, máx. 65; `total` sempre `nil`: o `result_set.total` conta todos os assinantes, não os encontrados (D-8) |
| `POST /subscriptions` | `subscriptions.create(payload)` | sim | `reference_id` (máx. 65), `plan.id`, `customer.id`, `payment_method[]` |
| `GET /subscriptions` + `POST /subscriptions` | `subscriptions.create_or_find(payload)` | sim | lista as que o filtro `reference_id` devolve, todas as páginas (§7), e cria só se nenhuma tiver o `reference_id`; devolve `SubscriptionResult(subscription, created?)`; veja abaixo |
| `GET /subscriptions` | `subscriptions.each` / `.all` | não | chave `subscriptions`; pagina como `customers` (observado) |
| `GET /subscriptions/{id}` | `subscriptions.find(id)` | não | campos em `PENDENCIAS-PAGBANK.md`; inexistente: 404 |
| `PUT /subscriptions/{id}/cancel` | `subscriptions.cancel(id)` | sim (máx. 64) | sem corpo; irreversível |
| `GET /subscriptions/{id}/invoices` | `subscriptions.invoices(id)` | não | `offset`, `limit` (padrão 100); lista inteira pela §7; chave `invoices` (P-5) |
| `GET /invoices/{id}/payments` | `invoices.payments(id)` | não | uma requisição, sem `offset`/`limit` (§7); chave `payments`, `result_set.total` |
| `POST /payments/{id}/refunds` | `payments.refund(id, payload)` | sim | `amount {value, currency}`; só estorno total |
| `GET /public-keys` | `public_keys.fetch` | não | retorna a String `public_key` ou levanta; documentado em `consultar-chave-publica-pagamento-recorrente` (P-8) |
| `PUT /public-keys` | `public_keys.create` | não | cria; retorna a String `public_key`. O consumidor decide quando chamar |

Regras comuns:

- Em `customers.create`, `customers.update_billing_info` e `subscriptions.create`
  (`payment_method[]` e `customer.billing_info[]`), um `card.security_code`
  informado que não seja String de 3 ou 4 dígitos levanta `InvalidInput` antes da
  requisição, sem citar o valor. A gem não converte: use `Card.security_code` (§12).
- Em `customers.search`, o termo precisa ser String UTF-8 não vazia e sem caractere de
  controle (`reference_id`, o mesmo e até 65); `offset` é `nil` ou inteiro a partir de 0 e
  `limit`, `nil` ou inteiro positivo. Fora disso, `ArgumentError` antes da requisição, sem
  citar o termo. 2xx sem o array `customers`, ou com item sem `id`, é `InvalidResponse`;
  `total` é `nil` quando `result_set.total` não vem como inteiro, e sempre em
  `search_by_reference_id` (D-8).
- `customers.search` e `search_by_reference_id` devolvem uma página: **não prova ausência**. Antes de criar assinante, o
  consumidor varre `customers.all`. A gem não confere `tax_id`; quem compara é o consumidor.

- `subscriptions.create_or_find` é o caminho para repetir uma criação que pode ter
  acontecido (`NetworkError`, `ServerError`, `InvalidResponse` em `create`; D-9). Antes de
  qualquer requisição exige `reference_id` (String não vazia, até 65) e `customer.id`
  (String não vazia) no payload, além da chave e do `security_code` como em `create`
  (`InvalidInput` ou `ArgumentError`). Depois pede `GET /subscriptions?reference_id=...`, todas as
  páginas (§7, com o `total` filtrado), e compara `reference_id` por igualdade exata, com
  qualquer status; o filtro casa por trecho e diferencia caixa (P-22), então só serve
  para reduzir a lista e a comparação é da gem:
  - nenhuma: `POST /subscriptions` com a mesma chave; `created?` verdadeiro;
  - uma, com o mesmo `customer.id`: devolve a existente, `created?` falso, sem `POST`;
  - uma de outro `customer.id` (ou sem `customer`) ou mais de uma: `AmbiguousSubscription`
    (`ids`; a mensagem não traz `reference_id` nem dado pessoal), sem `POST`;
  - listagem incompleta ou erro nela: o erro (`IncompleteListing`, `NetworkError`...), sem
    `POST`; falha no `POST` sobe como em `create`, e a gem não repete nenhuma requisição.
    Plano `INACTIVE` é recusa: `Unprocessable` (§8), nada criado, e repetir dá o mesmo.
  Não protege duas chamadas simultâneas com o mesmo `reference_id` (as duas listagens veem
  zero): serialize no consumidor (no sandbox, 4 threads criaram 4 assinaturas). Depois de um
  timeout em que o PagBank criou a assinatura, a listagem seguinte já a trazia (P-21,
  observado no sandbox; produção não testada). No hook, a listagem sai como `subscriptions.reconcile`.

- `plans.create_or_find` é o caminho para repetir uma criação de plano que pode ter
  acontecido (`NetworkError`, `ServerError`, `InvalidResponse` em `create`; D-9). Antes de
  qualquer requisição exige no payload `reference_id` (String não vazia, até 65),
  `amount.value` inteiro e, se presente, `interval` objeto (`InvalidInput`), além das
  regras de chave de `create` (opcional; `ArgumentError`). Os caracteres do `reference_id`
  não são conferidos: o `POST` recusa `.`, espaço e símbolos com 400 antes de criar, e o
  filtro devolve vazio para eles, sem 400 (medição da issue #61). Depois pede
  `GET /plans?reference_id=...`, todas as páginas (§7, com o `total` filtrado), e compara
  `reference_id` por igualdade exata, com qualquer status (`INACTIVE` incluído; P-22):
  - nenhum: `POST /plans` com a mesma chave (ou sem chave); `created?` verdadeiro;
  - um, com o mesmo `amount.value` e o mesmo `interval.unit` e `interval.length`:
    devolve o existente, `created?` falso, sem `POST`. `interval` omitido no payload, ou
    sem `unit` ou `length`, vale `MONTH` e 1, os padrões da página `criar-plano`
    (`[ASSUMPTION]`, P-24). `name` não é conferido (um `PUT` o muda);
  - um com outro valor ou outro `interval` (ou sem eles), ou mais de um: `AmbiguousPlan`
    (`ids`; a mensagem não traz `reference_id`), sem `POST`;
  - listagem incompleta ou erro nela: o erro, sem `POST`; falha no `POST` sobe como em
    `create`, e a gem não repete nenhuma requisição.
  Os limites são os de `subscriptions.create_or_find`: chamadas simultâneas não são
  protegidas (no sandbox, 4 threads criaram 4 planos) e produção não foi testada (P-21,
  P-22). Plano sem `reference_id`, ou com ele trocado por `PUT`, não é achado. Assinatura
  em plano `INACTIVE` levanta `Unprocessable` (422 `inactivated_plan`, §8): quem chama
  confere `plan.status`. No hook, a listagem sai como `plans.reconcile`.

- Payload é um `Hash` com os **nomes da API**, enviado como veio. A gem não renomeia campos.
  Payload de outro tipo (`items` que não é `Array`, na troca de cartão) levanta
  `ArgumentError` antes da requisição.
- Ids em caminho são codificados; id vazio, `.` ou `..`
  levanta `ArgumentError` antes da requisição (`.` e `..` mudariam o recurso apontado).
- Escrita aceita `idempotency:` (partes) **ou** `idempotency_key:` (pronta), nunca ambos.
  Onde a coluna diz "sim", um dos dois é obrigatório.
- Todo método aceita `context:` (Hash opaco devolvido no `on_request`).
- Valores monetários são inteiros em centavos; a gem não converte para reais.

## 6. Idempotência

- Header: **`idempotency-key`**. A doc mostra `x-idempotency-key`, recusado pelo sandbox.
- `PagBankSDK::IdempotencyKey.for(namespace, *parts)`: UUID v5 (RFC 4122; namespace
  convertido para 16 bytes) de `parts.join(':')`, sem hífens (32 hex).
- Parte `nil` ou vazia, nenhuma parte ou namespace que não seja UUID levanta
  `ArgumentError`; o `Client` recusa o namespace inválido já na construção.
- Chave pronta fora de 1 a 200 alfanuméricos (64 no cancelamento), `idempotency` junto com
  `idempotency_key`, ou falta das duas onde é obrigatória: `ArgumentError`, sem repetir o
  valor na mensagem.
- A doc de cancelamento e de estorno informa validade de 48 h: depois disso, não conte com
  a chave para evitar repetição. O erro `idempotency_key_in_use` (HTTP 409) é documentado
  em outra API. **A chave não deduplica** no sandbox: `POST /plans` e `POST /subscriptions` criaram um segundo objeto com a mesma chave e o mesmo corpo (D-9); o `reference_id` também não é único. Quem repete uma escrita reconcilia antes; para plano e assinatura, `plans.create_or_find` e `subscriptions.create_or_find` (§5) fazem isso. Chave explícita: só alfanumérico.

Vetores obrigatórios, com o namespace fictício `00000000-1111-4222-8333-444444444444`
(o consumidor testa a equivalência com o namespace dele):

| Partes | Chave |
|---|---|
| `1`, `"blob-ficticio"` | `11f6960c986d5787b08f01bc43e38b0d` |
| `1`, `"CUST_00000000-0000-0000-0000-000000000000"` | `f39bfd24e539576cb2617f4c62c97563` |
| `"cancel"`, `"SUBS_00000000-0000-0000-0000-000000000000"` | `16092672c24950fe9cd39e54923ec3f8` |
| `"refund"`, `"PAYM_00000000-0000-0000-0000-000000000000"` | `727e1f5a3eb55a1aa6b5b73c6f061f9d` |

Troca de cartão usa três partes: id da assinatura, `CUST_...` e o cartão cifrado.

## 7. Paginação

Vale para as listagens paginadas: `customers`, `subscriptions`, `subscriptions.invoices` e
a listagem interna de `plans.create_or_find` (chave `plans`; `offset` como número de página
confirmado no sandbox, medição da issue #61). `invoices.payments` está no fim da seção. `all` (e os métodos que retornam Array) devolve a lista **inteira** ou
levanta `IncompleteListing`; `each` é um Enumerator que levanta no mesmo ponto.

1. `limit=100` fixo; `offset` é o **número da página** (0, 1, 2…), nunca a quantidade de
   registros (documentação e D-6).
2. Itens são deduplicados por `id`; item sem `id` (String não vazia) levanta.
3. Com `result_set.total`: encerrar quando a quantidade de ids únicos atingir o total;
   página vazia antes disso levanta. Vale o maior total já informado, mesmo que uma página
   seguinte venha sem ele ou com um menor; total que não seja inteiro a partir de 0 levanta.
4. Sem total: encerrar **só** com página vazia. Página curta não encerra (o servidor pode
   limitar `limit` abaixo de 100).
5. Página cujo primeiro `id` já foi visto: offset ignorado, levanta.
6. Mais de 500 páginas: levanta.
7. Chave da lista ausente ou que não é array: levanta.
8. HTTP não 2xx ou erro de rede em qualquer página: levanta o erro, sem lista parcial.
9. Mais ids únicos que o total informado: levanta, antes de entregar a página.
10. Ao terminar, com mais de uma página de itens, reler todas menos a última; ids ou ordem
    diferentes levantam (registro incluído ou removido durante a varredura desloca as
    páginas). Reduz a janela de corrida, não a elimina.

`invoices.payments` não tem paginação na documentação: uma requisição, sem `offset` nem
`limit`. Levanta `IncompleteListing` se `result_set.total` faltar ou for maior que a
quantidade de ids únicos recebidos; valem também as proteções 7 e 8.

Uma spec deve provar que, com mais de 100 registros, a segunda requisição usa `offset=1`.

## 8. Respostas e erros

Objetos de leitura com os campos abaixo e `#to_h` com o hash cru (chaves String). Campo
ausente vira `nil`. `#inspect` não mostra dado pessoal nem de cartão.

| Classe | Leitores |
|---|---|
| `Plan` | `id`, `reference_id`, `status`, `amount_cents` |
| `Customer` | `id`, `reference_id`, `name`, `email`, `tax_id`, `phones`, `birth_date`, `address` |
| `Subscription` | `id`, `reference_id`, `status`, `customer_id`, `next_invoice_at`, `created_at` |
| `Invoice` | `id`, `status`, `amount_cents`, `occurrence`, `created_at` |
| `Payment` | `id`, `status`, `invoice_id`, `amount_cents`, `created_at` |
| `Refund` | `id`, `status`, `amount_cents`, `created_at` |

Caminhos que não têm o nome do leitor: `customer_id` é `customer.id`; `invoice_id` é
`invoice.id`; `amount_cents` é `amount.value`, exceto em `Payment`, onde é
`invoice.amount.value`. Em `Invoice` o caminho é `[ASSUMPTION]` (P-5). `#inspect` mostra só
`id` e `status`.

Status ficam como a String da API (constantes em `PagBankSDK::Status::Subscription` e
`PagBankSDK::Status::Invoice`, cada um com `ALL`). Assinatura:
`ACTIVE EXPIRED CANCELED SUSPENDED OVERDUE TRIAL PENDING PENDING_ACTION`. Fatura:
`PAID UNPAID WAITING OVERDUE`. Datas ficam como String; o consumidor interpreta.

| Erro (`< PagBankSDK::Error`) | Quando |
|---|---|
| `NetworkError` (`#timeout?`) | timeout, DNS, conexão, TLS |
| `ValidationError` | 400, 406, 415 |
| `Unauthorized` | 401, 403 |
| `NotFound` | 404 |
| `Conflict` | 409 |
| `Unprocessable` | 422: fora de `codigos-de-erros-assinaturas`; observado só em `POST /subscriptions` com plano `INACTIVE` (`inactivated_plan`, sem `parameter_name`; nada criado) |
| `ServerError` | 5xx |
| `InvalidResponse` | 2xx ilegível ou sem o campo esperado (§4) |
| `InvalidInput` | valor recusado pela gem antes da requisição (§12) |
| `IncompleteListing` | proteções da §7 |
| `AmbiguousMatch` (`#ids`) | base de `AmbiguousSubscription` e `AmbiguousPlan`: `create_or_find` não sabe qual objeto existente é o pedido; nada foi criado |
| `AmbiguousSubscription` (`#ids`) | `subscriptions.create_or_find`: mais de uma assinatura com o `reference_id`, ou a única é de outro assinante (§5) |
| `AmbiguousPlan` (`#ids`) | `plans.create_or_find`: mais de um plano com o `reference_id`, ou o único tem outro `amount.value` ou `interval` (§5) |

`Error#status`, `#body` (filtrado), `#errors` (de `error_messages[]`: `code`, `error`,
`description`, `parameter_name`), `#fields` (cada `parameter_name` cortado no primeiro `.`
ou `[`, sem repetição: `phones[0].number` vira `phones`).
A mensagem nunca inclui token nem dado pessoal. 3xx e 4xx fora da tabela levantam `Error`.
`Unprocessable` não herda de `ValidationError`: o `inactivated_plan` não aponta campo
(`fields` vazio) e vem de plano inativo, não de dado do pagador. A classe vale para o 422
de qualquer endpoint; "nada criado" só foi observado em `POST /subscriptions`.

`Error#body` não JSON (proxy, HTML) vira `"[não JSON: N bytes]"`, e no `/oauth2/token` é
sempre `nil`. A máscara de `description` da §9 vale também em `Error#errors` e na mensagem.

Depois de `NetworkError` ou `ServerError` numa escrita, o resultado é **desconhecido**:
documentar no README.

## 9. Observabilidade e filtro

`on_request.call(entry)` uma vez por requisição HTTP, inclusive em falha:

```ruby
{ service:, method:, endpoint:, path:, request_payload:, response_status:, response_body:,
  error_message:, idempotency_key:, context: }
```

- `service`: nome do recurso e método (`"customers.create"`). `endpoint`: caminho **modelo**
  (`/subscriptions/{id}/cancel`); o caminho real vai em `path:`. O consumidor mapeia para as
  próprias colunas e decide o que grava.
- Casamento de chave **parcial** e sem caixa para `encrypted`, `security_code`, `token`,
  `secret`, `password`, `challenge`, `cvv`, `cvc`, `card_number`, `cpf`, `tax_id`, `email`;
  `passw`, `_key`, `crypt`, `salt`, `certificate`, `otp`, `ssn`; exato para os demais
  (`name`, `number`, ...).
- Dados **já filtrados**, em cópia; exceção do gancho vira `logger.warn`, nunca sobe.
- `endpoint` e `path` nunca levam query string; o termo de busca nunca é registrado, nem em
  `error_message` (mensagens de rede são montadas sem a URL completa).
- Mascarar em qualquer profundidade, no pedido e na resposta: `encrypted`,
  `security_code`, `number`, `cvv`, `cvc`, `token`, `first_digits`,
  `last_digits`, `exp_month`, `exp_year`, `holder`, `access_token`, `challenge`,
  `password`, `secret`, `tax_id`, `cpf`, `email`, `name`, `phones`,
  `birth_date`, `address`.
- `name` e `number` são mascarados em qualquer lugar, inclusive no nome do plano: o filtro
  não adivinha se é de pessoa.
- O token e os valores sensíveis do pedido (4 caracteres ou mais) são apagados mesmo que a
  resposta os repita sob outra chave. Número JSON só é apagado quando é igual ao valor
  inteiro.
- O termo de busca é apagado com **qualquer tamanho**, sem diferenciar caixa, também na
  forma codificada em URL. Com menos de 4 caracteres, só quando não está colado a outra
  letra ou dígito. Valem também o termo sem os espaços das bordas (o HTTP os remove do
  header) e, para CPF e CNPJ, as formas com e sem pontuação.
- O CVV (`security_code`, `cvv`, `cvc`) é apagado com **qualquer tamanho**, em texto ou
  número, inclusive com zeros à esquerda perdidos. Não é apagado dentro de uma sequência
  maior de dígitos, para não destruir valores e ids.
- `error_messages[].description` passa por máscara de e-mail e de sequências com 11 ou mais dígitos, mesmo separados por
  espaço, ponto, hífen ou barra (CPF formatado, cartão em grupos).
- `/oauth2/token`: corpo da resposta **nunca** vai ao gancho.
- Corpo não JSON vai como `"[não JSON: N bytes]"`.

## 10. Webhook

```ruby
event = PagBankSDK::Webhook.parse(raw_body_or_hash)
event.event            # "subscription.recurrence"
event.env              # String ou nil
event.resource         # Hash
event.resource_id      # resource.id, nunca o id do topo
event.reference_id
event.customer_id      # resource.customer.id
event.initial_payment_approved?
```

- `initial_payment_approved?`: `event == "subscription.initial"`,
  `resource.status == "ACTIVE"` e algum `resource.current_invoice.payments[].status ==
  "APPROVED"`.
- `Event#inspect` mostra só `event`, `env` e `resource_id`: o `resource` tem dado pessoal e
  de cartão.
- Payload malformado devolve `nil` nos campos; JSON inválido levanta `InvalidResponse`.
  Os leitores de texto só devolvem String e `resource` só Hash.
- `parse` com Hash exige chaves String. O caminho `current_invoice.payments` não está na
  página; foi observado no sandbox (P-16, 2026-12-08), com `APPROVED` na primeira cobrança
  aprovada e `DENIED` na negada. Fixtures sintéticas desse formato em
  `spec/fixtures/webhook/`.
- Envelope observado (D-4): `env` (`"sandbox"`), `event`, `resource`; `links` só dentro de
  `resource`; `customer.billing_info.updated` traz também `date`. A gem não lê `date`.
- Cobrança negada observada no sandbox (2026-12-09): a recorrência chega como
  `subscription.recurrence` (`OVERDUE`, fatura `occurrence` 2, pagamento `DENIED`; P-13);
  a retentativa automática da primeira cobrança chega de novo como `subscription.initial`.
  A gem não tem leitor de recorrência: a aplicação lê `resource` e trata o mesmo evento
  repetido. `retries[].retried_at` vem como a String `"null"` ou com a zona entre colchetes
  (`...-03:00[Etc/GMT+3]`), fora do ISO 8601; a gem não o lê.
- Constantes em `PagBankSDK::Webhook::Events`: `plan.{created,updated,activated,inactivated}`,
  `coupon.{created,activated,inactivated}`, `customer.{created,updated,billing_info.updated}`,
  `subscription.{initial,updated,activated,suspended,recurrence,expired,canceled,migrated}`,
  `refund.created`. Evento desconhecido não é erro.

### Assinatura (`x-payload-signature`)

```ruby
PagBankSDK::Webhook.valid_signature?(raw_body, header, public_key) # => true/false
PagBankSDK::Webhook.fetch_public_key(token:, environment: nil, base_url: nil) # (P-10)
```

- ECDSA com SHA-256 sobre o corpo **cru**, antes de qualquer parse. Observado no sandbox
  (P-10, 2026-12-08): toda notificação de Assinaturas trouxe o header, com uma assinatura
  Base64 (DER de 70 a 72 bytes), válida com a chave de `GET /public-keys/webhook`.
- Chave pública: Base64 de DER X.509 (SubjectPublicKeyInfo). Assinatura: Base64.
- O header pode trazer várias assinaturas separadas por vírgula (rotação): remover espaços
  e aceitar se uma for válida.
- Header vazio, Base64 inválido, chave ilegível, que não seja EC ou que seja **privada**:
  `false`, sem exceção.
- Chave: `GET /public-keys/webhook` em `https://sandbox.api.pagseguro.com` (host
  diferente do de Assinaturas), resposta `public_key`, como em `consultar-chave-publica`.
  O `?type=webhook` de `validacao-de-autenticidade` não é rota: o sandbox respondeu 403
  (P-10). Produção não documentada: exige `base_url`.
- `public_key` ausente, vazio ou que não seja String levanta `InvalidResponse`, com
  `status`.

## 11. Connect

```ruby
PagBankSDK::Connect.public_key_for(private_key_pem)      # PEM público derivado
PagBankSDK::Connect.decrypt(encrypted_base64, private_key)
connect = PagBankSDK::Connect.new(token:, private_key:, environment: nil,
                                  client_id: nil, client_secret: nil, base_url: nil,
                                  open_timeout: 5, read_timeout: 10, write_timeout: 10,
                                  logger: nil, on_request: nil)
connect.challenge(context: {})   # => Data(:access_token, :challenge) já decifrado
```

- Host: `https://sandbox.api.pagseguro.com` / `https://api.pagseguro.com`; `base_url`
  sobrescreve. Os dois são fixos, por decisão do mantenedor (2026-12-05, issue #38). As
  páginas divergem:
  [`connect-challenge`](https://developer.pagbank.com.br/docs/connect-challenge) liga o
  challenge à API de Transferência, que
  [`ambientes-disponiveis`](https://developer.pagbank.com.br/docs/ambientes-disponiveis)
  põe em hosts `secure.*`;
  [`obter-access-token`](https://developer.pagbank.com.br/reference/obter-access-token)
  documenta `/oauth2/token` sem `secure.`. No sandbox (2026-12-07), a rota respondeu no
  host geral, e `secure.*` encerrou a conexão no TLS sem certificado de cliente (P-11).
- `POST /oauth2/token`, corpo `{ "grant_type": "challenge", "scope": "certificate.create" }`;
  `X_CLIENT_ID` / `X_CLIENT_SECRET` só quando informados (P-11). No sandbox, o Bearer do
  token da API é conferido (sem ele, 401 `41008`) e esse corpo passa pela validação: outro
  `scope` (inclusive `create.certificate`) ou `grand_type` é 400 `41001`.
- Pré-requisito do PagBank: a URL da chave pública cadastrada para a conta
  ([guia](https://developer.pagbank.com.br/docs/connect-challenge)). Sem ela, 404
  `41013 not_found_url`, levantado como `NotFound` com o código na mensagem (observado no
  sandbox; [códigos](https://developer.pagbank.com.br/reference/codigos-de-erro-connect)).
- Os campos da resposta (`access_token`, `challenge`) seguem a referência: nenhum challenge
  foi emitido no sandbox ainda (P-11).
- O uso do resultado é da aplicação: `POST /certificates` com o `access_token` como Bearer e
  o challenge decifrado em `X_CHALLENGE`
  ([referência](https://developer.pagbank.com.br/reference/criar-certificado-digital)). A
  gem não cria certificado.
- `client_id` e `client_secret`, quando não são `nil`, precisam ser String não vazia, sem
  espaço nem caractere de controle; senão `Connect.new` levanta `ArgumentError` com o nome
  do parâmetro. O formato é escolha da gem, não da documentação. Um não exige o outro.
- Decifração RSA-OAEP com SHA-256 no hash **e** no MGF1:
  `key.decrypt(bytes, 'rsa_padding_mode' => 'oaep', 'rsa_oaep_md' => 'sha256', 'rsa_mgf1_md' => 'sha256')`.
- O token vale 30 s pelo guia e por
  [`codigos-de-erro-certificado-digital`](https://developer.pagbank.com.br/reference/codigos-de-erro-certificado-digital)
  (o exemplo da referência traz `expires_in` 300; não medido): a gem não faz cache.
  `#inspect` do resultado não mostra os valores.
- Erro de decifração vira `PagBankSDK::Error` sem o conteúdo.
- `private_key` é um PEM sem senha ou `OpenSSL::PKey::RSA` com 2048 bits ou mais
  ([guia](https://developer.pagbank.com.br/docs/connect-challenge)); outra coisa é
  `ArgumentError`, em `new`, `decrypt` e `public_key_for`.
- Resposta sem `access_token` (ou com um que não seja String não vazia) ou sem `challenge`
  é `InvalidResponse`, sem o corpo.
- Em `#challenge`, todo erro sobre a resposta (inclusive o de decifração) leva `status`, e
  o `on_request` recebe o mesmo `error_message`, numa única chamada.

## 12. Utilitários

- `PagBankSDK::Card.security_code(raw)`: só dígitos, zeros à esquerda até 3; Amex mantém 4.
  Resultado é String (nunca `to_i`). Vazio ou sem dígito levanta `PagBankSDK::InvalidInput`.
  `"abc"` não vira `000`: levanta antes da requisição, e quem chama trata o erro.

## 13. Critérios de aceite da 0.1.0

- [ ] Todos os endpoints da §5 com spec: método, caminho, headers, corpo, parsing e erros.
- [ ] Vetores da §6 passando.
- [ ] Uma spec por proteção da §7.
- [ ] Nenhum campo da §9 chega ao gancho ou à mensagem de erro, mesmo aninhado.
- [ ] `max_retries = 0` coberto por spec.
- [ ] Assinatura de webhook testada com par EC gerado na spec.
- [ ] Connect testado com par RSA gerado na spec.
- [ ] Cobertura mínima 95% linhas / 85% ramos; `just ci` verde em 3.3, 3.4 e estável.
- [x] Semântica de `offset` conferida na documentação e no sandbox (D-6).
- [ ] Demais pendências (`PENDENCIAS-PAGBANK.md`) testadas ou documentadas no README.
