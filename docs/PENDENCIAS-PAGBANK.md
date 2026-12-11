# Pendências e divergências do PagBank

Estado: **observado** (visto no sandbox ou em produção) ou **aberto**
(`[ASSUMPTION]`, confirmar no sandbox antes do release). Doc consultada em 2026-12-05.
O que não der para validar por requisição segue a documentação oficial.

## Divergências confirmadas

| # | Assunto | Doc | Observado |
|---|---|---|---|
| D-1 | Header de idempotência | `x-idempotency-key` | recusado com `invalid_parameter`; só `idempotency-key` funciona (2026-08-01) |
| D-2 | Valor da chave | alfanumérico, máx. 200 (64 no cancelamento) | UUID com hífen é recusado |
| D-3 | `plan` na assinatura | `plan.id` | objeto inline falha com 400 |
| D-4 | Envelope do webhook | `env` (`"qa"` no exemplo), `event`, `resource`, `links` | id em `resource.id` (2026-10-20); no sandbox, `env` `"sandbox"`, sem `links` no topo (só em `resource`) e, em `customer.billing_info.updated`, um `date` a mais no topo (2026-12-08, issue #58) |
| D-5 | Primeira cobrança | evento `subscription.initial` | chega também com `OVERDUE` + `DENIED`; só `ACTIVE` + `APPROVED` confirma. Confirmado no sandbox em `resource.status` e `resource.current_invoice.payments[].status` (2026-12-08, issue #58) |
| D-6 | `offset` nas listagens | "Número da página que deseja consultar [...] igual ou maior que zero, representando o deslocamento da página desejada" | confirma o **número da página**, a partir de 0: com `limit=2`, `offset=1` traz o 3º e o 4º itens (sandbox, 2026-12-05) |
| D-7 | `result_set` | `total` documentado em assinantes e pagamentos da fatura | `customers` e `subscriptions` enviam `total`, `offset`, `limit`; `invoices` e `payments` só `total` (sandbox, 2026-12-05) |
| D-8 | `total` da busca por `reference_id` | `result_set.total` da listagem de assinantes | com `reference_id` o `total` vem sem filtro: 10, com 1 item (sandbox, 2026-12-06). A gem devolve `total` sempre `nil` em `search_by_reference_id`, sem repassar o número (issue #53) |
| D-9 | Chave de idempotência | a chave evita repetição | repetir a mesma chave e o mesmo corpo criou **outro** plano e **outra** assinatura (as duas com o mesmo `reference_id`, que também não é único). Em assinantes, estorno e cancelamento a segunda chamada foi recusada por regra de negócio (409 de `tax_id` repetido, 400 "já estornado", 409 de status final), sem erro de chave em uso. Quatro threads simultâneas com a mesma chave e o mesmo corpo criaram **quatro** assinaturas (sandbox, 2026-12-06) |
| D-10 | Termo com acento em `q` | `q` filtra assinantes | `José` (UTF-8 ou NFD) não acha o assinante `José Sintético Teste`; `Jose` acha; em ISO-8859-1 o sandbox responde 403. A gem remove as marcas de acento latinas do termo antes de enviar, e `José` passou a achar (2026-12-06) |
| D-11 | Plano `INACTIVE` em `POST /subscriptions` | `codigos-de-erros-assinaturas` só cita 400, 401, 403, 404, 406 e 415, e a tabela de códigos não traz `inactivated_plan`; `criar-assinatura` documenta 200 e 400; `inativar-plano` só diz que não se associa assinatura a plano inativo (páginas relidas em 2026-12-06) | 422 `inactivated_plan`, sem `parameter_name`, nenhuma assinatura criada (sandbox, 2026-12-06, medição da issue #61). A gem levanta `Unprocessable` para todo 422 (issue #66); "nada criado" só vale para esse endpoint |

## Abertas

| # | Assunto | Escolha atual | O que confirmar |
|---|---|---|---|
| P-1 | URL de produção de Assinaturas | `:production` = `api.assinaturas.pagseguro.com` (https), por decisão do mantenedor (2026-12-06). Fonte: [`criptografia-e-chave-publica`](https://developer.pagbank.com.br/docs/criptografia-e-chave-publica), que dá esse host para criar a chave pública em produção; o host de sandbox segue o mesmo padrão. [`ambientes-disponiveis`](https://developer.pagbank.com.br/docs/ambientes-disponiveis) não lista Assinaturas (só `api.pagseguro.com` e `secure.api.pagseguro.com`) | que o host responde aos demais endpoints de Assinaturas na primeira chamada real de produção |
| P-3 | Máximo de `limit` (o `offset` está resolvido em D-6) | `limit=100` | `limit=1000` e `limit=100000` são aceitos (o `result_set.limit` repete o valor), mas o sandbox tinha só 10 registros: o teto real é desconhecido. Não afeta a completude, conferida por `total` e página vazia |
| P-5 | Campos das faturas | chave `invoices`, campo `occurrence` (observados no sandbox, 2026-12-05) | sem schema na doc; falta confirmar em produção e se o valor é `amount.value` |
| P-8 | `/public-keys` | `GET` lê (observado em 2026-12-06: Base64 de DER de uma chave RSA) (página `consultar-chave-publica-pagamento-recorrente`: `public_key`, `created_at`; observado: `public_key`, `links`), `PUT` sem corpo cria | se o `PUT` rotaciona a chave (a página não diz) |
| P-10 | Assinatura do webhook | verificada conforme a doc; nunca testada com um webhook real. Chave: `GET /public-keys/webhook` em `sandbox.api.pagseguro.com`, como em [`consultar-chave-publica`](https://developer.pagbank.com.br/reference/consultar-chave-publica); observado no sandbox (2026-12-06, issue #54): EC `prime256v1`, Base64 de DER X.509, campos `public_key` e `created_at` | o host de produção da chave (nenhuma página o dá). Header e chave confirmados no sandbox em notificação real (2026-12-08, issue #58, seção abaixo) |
| P-11 | Connect challenge | Bearer do `api_token`; corpo `grant_type` `challenge` e `scope` `certificate.create`; resposta com `access_token` e `challenge` (referência `obter-access-token`); validade não controlada pela gem. Host fixo, por decisão do mantenedor (2026-12-05): `sandbox.api.pagseguro.com` / `api.pagseguro.com`. Observado no sandbox (2026-12-07, issue #55): rota no host geral, Bearer conferido, corpo da gem aceito pela validação; sem a URL da chave pública cadastrada, 404 `41013 not_found_url` (seção abaixo). Em 2026-12-09, mesmo 41013; URL enviada para cadastro, aguardando aprovação ([`HOMOLOGACAO.md`](HOMOLOGACAO.md)) | com a URL cadastrada: os campos reais da resposta e a decifração; a validade real (guia e [`codigos-de-erro-certificado-digital`](https://developer.pagbank.com.br/reference/codigos-de-erro-certificado-digital): 30 s; exemplo de `obter-access-token`: `expires_in` 300), que só se mede usando o token em `POST /certificates` (escrita) |
| P-14 | Conta PF | não suportada | a doc diz que a API é só para PJ (401/403) |
| P-15 | `Content-Type` em `PUT` sem corpo | a gem não define; no Ruby 3.3 o `net/http` acrescenta `application/x-www-form-urlencoded` | se `public_keys.create` (W8) é aceito assim; o cancelamento foi aceito no sandbox (2026-12-05) |
| P-21 | Assinatura ou plano recém-criado na listagem | `subscriptions.create_or_find` e `plans.create_or_find` presumem que o objeto cuja criação deu erro aparece na listagem filtrada por `reference_id`; observado no sandbox (2026-12-06): depois de um timeout de leitura em que o servidor criou, a primeira listagem seguinte já o trazia, em assinaturas e em planos (medição da issue #61) | as páginas `listar-assinaturas` e `listar-planos` não falam de atraso; confirmar em produção |
| P-22 | Filtro `reference_id` em `GET /subscriptions` e `GET /plans` | `subscriptions.create_or_find` e `plans.create_or_find` usam o filtro, paginam e comparam por igualdade exata na gem | a página descreve o parâmetro como "destinado a clientes que tiveram seus dados importados". Observado no sandbox (2026-12-06): vale para assinaturas e planos criados pela API, casa por trecho, diferencia caixa, devolve qualquer status e traz o `result_set.total` filtrado. Em planos, o filtro vazio deixa de fora os planos sem `reference_id` e valor com caractere recusado na criação volta vazio, sem 400 (medição da issue #61); confirmar em produção |
| P-23 | `total` da busca com `q` | `customers.search` repassa o `result_set.total` como quantidade de achados: no sandbox (2026-12-06) veio filtrado, mas só com resultados de uma página | com o token do sandbox, um termo que case com mais registros que o `limit` (por exemplo `limit=2` e um trecho de nome comum a 3 ou mais assinantes sintéticos): o `total` deve ser igual à soma de `items` de todas as páginas (`offset` 0, 1... até a vazia) e menor que o `total` de `GET /customers` sem filtro. Se não for, `search` passa a devolver `nil`, como em D-8 |
| P-24 | Padrão de `interval` em `POST /plans` | `plans.create_or_find` compara um payload sem `interval` (ou sem `unit` ou `length`) com `MONTH` e 1, os padrões da página [`criar-plano`](https://developer.pagbank.com.br/reference/criar-plano) (`[ASSUMPTION]`) | criar no sandbox um plano sem `interval` e conferir `interval.unit` e `interval.length` na resposta e na listagem. Padrão errado não duplica: o achado diverge e sai `AmbiguousPlan` |
| P-20 | Campos de `GET /subscriptions/{id}` e de `GET /subscriptions` | lê `id`, `reference_id`, `status`, `customer.id`, `next_invoice_at`, `created_at`; chave `subscriptions` | `consultar-assinatura` e `listar-assinaturas` não têm schema de resposta nem paginação; nomes observados só no sandbox |

## Webhook na documentação (2026-12-05)

Leitura de [`validacao-de-autenticidade`](https://developer.pagbank.com.br/reference/validacao-de-autenticidade),
sem requisição (P-10):

- Manda guardar a chave em cache e, sem assinatura válida, não processar e responder erro
  de autenticação (o exemplo usa 401).
- Renovação por `PUT /public-keys` com `{"type": "webhook"}`, só após sete dias; na
  transição o header pode trazer a assinatura antiga e a nova. A gem não oferece a
  renovação.
- Pede confirmar a URL de produção do endpoint de chaves.

## Notificação real no sandbox (2026-12-08 e 2026-12-09, issue #58)

Escritas autorizadas pelo mantenedor, só no sandbox: `PUT /preferences/notifications` com a
URL de um túnel (a original salva e restaurada no fim), um plano diário (`DAY`, 1), troca do
cartão de um assinante sintético e duas assinaturas. Cartões de teste com o número puro em
`billing_info.card`, como no exemplo de `criar-assinatura`. Receptor próprio, que guardou
o corpo cru e os headers; nada real versionado (fixtures sintéticas em
`spec/fixtures/webhook/`).

- `GET /preferences/notifications`: 200 com `urls` (array) e `email.merchant.enabled`,
  `email.customer.enabled`. `PUT` com só `urls`: 200 sem corpo; o `GET` seguinte trouxe a
  URL nova e manteve `email`.

| Ação | Entrega | `resource` |
|---|---|---|
| `POST /plans` | `plan.created`, cerca de 9 s depois | `id`, `status` `ACTIVE`, `interval`, `trial`, `links` |
| troca do cartão para `5394920415356544` | `customer.billing_info.updated`, cerca de 23 s depois, **após** o `subscription.initial` seguinte | `billing_info`, `email`, `id`, `links`, `name`; envelope com `date` |
| `POST /subscriptions` (201 `ACTIVE`) | `subscription.initial`, cerca de 5 s depois | `status` `ACTIVE`; `current_invoice.status` `PAID`, `payments[0].status` `APPROVED` |
| troca do cartão para `5200489065784203` | `customer.billing_info.updated` | como acima |
| `POST /subscriptions` (201 `OVERDUE`) | `subscription.initial`, cerca de 5 s depois | `status` `OVERDUE`; `current_invoice.status` `OVERDUE`, `paid_at` nulo, `payments[0].status` `DENIED`; `retries` `[{attempt: "FIRST", retried_at: "null", status: "SCHEDULED"}]` (`retried_at` é a String `"null"`) |
| retentativa automática da primeira cobrança negada (2026-12-09 05:02, sem ação nossa) | `subscription.initial` **de novo**, cerca de 90 s depois do pagamento | `status` `OVERDUE`; mesma fatura (`occurrence` 1), agora com dois `payments`, ambos `DENIED`; `retries` `FIRST` `AUTOMATICALLY_EXECUTED` com `retried_at` `"2026-12-09T05:04:00.526498012-03:00[Etc/GMT+3]"` (não é ISO 8601: tem a zona entre colchetes) e `SECOND` `SCHEDULED` |
| recorrência da assinatura aprovada (2026-12-09 06:03; `next_invoice_at` era só a data) | `subscription.recurrence`, cerca de 90 s depois do pagamento | `status` `OVERDUE`; fatura nova, `occurrence` 2, `status` `OVERDUE`, `paid_at` nulo, `payments[0].status` `DENIED`; `retries` `[{attempt: "FIRST", retried_at: "null", status: "SCHEDULED"}]`; `next_invoice_at` avançou para 2026-12-10; `payment_method[0].card.token` mascarado (`CARD_` + 3 caracteres + `*`) |
| `PUT /subscriptions/{id}/cancel` nas duas (204), 2026-12-09 09:08 | `subscription.canceled`, cerca de 4 s depois, uma por assinatura | `status` `CANCELED`, `next_invoice_at` nulo; a fatura em aberto passa de `OVERDUE` a `UNPAID`, com `payments` nulo; as retentativas `SCHEDULED` passam a `CANCELED`; os `links` vêm com `http://` e o host (antes, caminho relativo); o `card.token` volta inteiro e é o mesmo do cartão atual do assinante |

- **P-10 (header).** As 9 entregas trouxeram `x-payload-signature` com uma assinatura só
  (Base64, sem vírgula, DER de 70 a 72 bytes), válida pela gem sobre o corpo cru com a
  chave EC de `GET /public-keys/webhook` no host geral. Sem `x-authenticity-token`.
  Headers: `content-type` `application/json`, `user-agent` `Go-http-client/2.0`. O corpo
  veio em JSON compacto. Produção não testada.
- **P-16.** O caminho `resource.current_invoice.payments[].status` existe: `APPROVED` com
  `ACTIVE`, `DENIED` com `OVERDUE`. `initial_payment_approved?` devolveu `true` e `false`.
  Resolvida.
- **D-4.** Envelope `env`, `event`, `resource`; `env` `"sandbox"`; `links` só em
  `resource`. O token do cartão veio como `CARD_...` (a página mostra `TOKE_...`).
- **Ordem.** As entregas não seguem a ordem dos eventos (troca de cartão notificada depois
  da assinatura criada em seguida).
- **P-13 (resolvida no sandbox).** A recorrência negada chega como
  `subscription.recurrence`, com a assinatura `OVERDUE` e a fatura da `occurrence` 2
  `OVERDUE`, sem `paid_at`, com o pagamento `DENIED` e uma retentativa `SCHEDULED`. Não
  chegou `subscription.suspended` nem `subscription.updated` (até a rodada das 08:14).
  Produção não testada.
- **Retentativa.** A cobrança negada é tentada de novo sozinha; a primeira negada voltou
  como `subscription.initial`, então a mesma assinatura recebe esse evento mais de uma vez.
- **Cartão da recorrência.** Na recorrência, o `payment_method` da assinatura aprovada
  passou a mostrar o cartão atual do assinante (`520048...4203`, da troca feita depois de
  criá-la), não o da criação (`539492...6544`). Os dois cartões de teste negam a
  recorrência, então a negação não prova qual deles foi cobrado: só o que o `payment_method`
  mostra.

## URL de notificação na documentação (2026-12-08, issue #58)

Leitura, sem requisição. `webhooks-assinaturas` (atualizada em 2026-08-26) e
`validacao-de-autenticidade` (2026-09-15) não mudaram desde 2026-12-06: o exemplo segue sem
`current_invoice` (P-16), nenhuma das duas documenta os headers da entrega, a retentativa, o
status esperado nem a cobrança negada (P-13).

- A URL se cadastra por API, no host de Assinaturas:
  [`consultar-preferencias-notificacoes`](https://developer.pagbank.com.br/devpagbank/reference/consultar-preferencias-notificacoes)
  (`GET /preferences/notifications`, resposta sem schema, exemplo `{}`) e
  [`alterar-preferencias-notificacoes`](https://developer.pagbank.com.br/devpagbank/reference/alterar-preferencias-notificacoes)
  (`PUT`, corpo `urls`, array de String, e `email.merchant.enabled`,
  `email.customer.enabled`; nada obrigatório). Só o host de sandbox aparece. A gem não
  oferece o cadastro.
- As páginas divergem: o `PUT` diz que "as notificações serão enviadas apenas para a última
  URL informada"; `webhooks-assinaturas` manda cadastrar "um ou mais URLs".
- Em `validacao-de-autenticidade`, os colchetes de `x-payload-signature = [a, b]` são
  notação: o exemplo em Node separa o header por vírgula e apara, como a gem. O formato
  real com duas assinaturas não foi observado.

## Chave do webhook no sandbox (2026-12-06, issue #54)

As páginas divergem na rota: [`validacao-de-autenticidade`](https://developer.pagbank.com.br/reference/validacao-de-autenticidade)
usa `GET /public-keys?type=webhook`; [`consultar-chave-publica`](https://developer.pagbank.com.br/reference/consultar-chave-publica)
usa `GET /public-keys/{type}`. Nenhuma das duas dá host de produção, e nenhuma página de
Assinaturas documenta chave de webhook. Só leituras, com o token de Assinaturas do sandbox,
uma variante por vez:

| Host | Requisição | Resposta |
|---|---|---|
| `sandbox.api.pagseguro.com` | `GET /public-keys?type=webhook` | 403, `x-amzn-errortype: IncompleteSignatureException` |
| `sandbox.api.pagseguro.com` | `GET /public-keys` | 403, o mesmo |
| `sandbox.api.pagseguro.com` | `GET /public-keys?type=webhook`, sem `Authorization` | 403, `MissingAuthenticationTokenException` |
| `sandbox.api.pagseguro.com` | `GET /public-keys/webhook` | 200, EC `prime256v1`; `public_key` e `created_at` (Integer) |
| `sandbox.api.pagseguro.com` | `GET /public-keys/webhook`, sem `Authorization` | 401, corpo vazio |
| `sandbox.api.pagseguro.com` | `GET /public-keys/card` | 200, RSA 2048 |
| `sandbox.api.assinaturas.pagseguro.com` | `GET /public-keys?type=webhook` | 200, EC `prime256v1`; `public_key` e `links` |
| `sandbox.api.assinaturas.pagseguro.com` | `GET /public-keys/webhook` | 405 |

- O 403 não era escopo do token: a forma com query não é rota. Sem `Authorization`, a rota
  que existe responde 401 e a que não existe responde 403 `Missing Authentication Token`.
- A chave EC é a mesma nos dois hosts (impressão digital SHA-256 do DER igual), e a chave
  `card` do host geral é a mesma de `GET /public-keys` de Assinaturas.
- A gem usa a rota documentada e observada (`/public-keys/webhook` no host geral). O
  `?type=webhook` no host de Assinaturas funcionou, mas não tem página: não é usado.

## Connect challenge no sandbox (2026-12-07, issue #55)

Páginas relidas em 2026-12-07 (todas atualizadas pelo PagBank em 2026-08-26, salvo
`certificado-digital`, em 2026-10-16):

- [`connect-challenge`](https://developer.pagbank.com.br/docs/connect-challenge) escreve
  `grand_type`, dá 30 s de validade e diz que a URL da chave pública é cadastrada no
  sandbox por formulário (prazo de até 2 dias úteis) e em produção em Vendas > Integrações.
- [`obter-access-token`](https://developer.pagbank.com.br/reference/obter-access-token):
  `POST /oauth2/token` em `sandbox.api.pagseguro.com`, `Authorization: Bearer`,
  `X_CLIENT_ID` e `X_CLIENT_SECRET`; exemplo do challenge com `access_token`, `token_type`,
  `expires_in` (300), `scope` e `challenge`.
- [`criar-certificado-digital`](https://developer.pagbank.com.br/reference/criar-certificado-digital)
  é a chamada seguinte: `POST /certificates` com o `access_token` como Bearer e o challenge
  decifrado no header `X_CHALLENGE`; o escopo aparece como `create.certificate`.
  [`certificado-digital`](https://developer.pagbank.com.br/docs/certificado-digital): o
  certificado (mTLS) é obrigatório em `secure.api.pagseguro.com`, e criar outro invalida o
  anterior na hora. A gem não cria certificado.
- [`codigos-de-erro-connect`](https://developer.pagbank.com.br/reference/codigos-de-erro-connect):
  41013 `not_found_url`, "A URL não está parametrizada para o cliente informado"; 41014 a
  41016 são a URL sem o retorno esperado, em formato inválido ou com chave inválida.
  [`codigos-de-erro-certificado-digital`](https://developer.pagbank.com.br/reference/codigos-de-erro-certificado-digital):
  `invalid_token` quando o token "tenha excedido o tempo de validade de 30 segundos".

Medição com o token de Assinaturas do sandbox e uma aplicação Connect do mantenedor (com
`client_id`, `client_secret` e chave), `POST /oauth2/token`, uma variante por vez. Corpo
`{"grant_type":"challenge","scope":"certificate.create"}` salvo onde indicado:

| Host | Variante | Resposta |
|---|---|---|
| `sandbox.api.pagseguro.com` | rota inexistente, sem `Authorization` (controle) | 403, `x-amzn-errortype: MissingAuthenticationTokenException` |
| `sandbox.api.pagseguro.com` | sem `Authorization` | 401, `41008 invalid_token` |
| `sandbox.api.pagseguro.com` | Bearer inválido | 401 |
| `sandbox.api.pagseguro.com` | Bearer, sem `X_CLIENT_*` | 404, `41013 not_found_url` |
| `sandbox.api.pagseguro.com` | Bearer, `X_CLIENT_ID` e `X_CLIENT_SECRET` | 404, `41013 not_found_url` |
| `sandbox.api.pagseguro.com` | Bearer, só `X_CLIENT_ID` | 404, `41013 not_found_url` |
| `sandbox.api.pagseguro.com` | `X_CLIENT_*` sem `Authorization` | 401 |
| `sandbox.api.pagseguro.com` | Bearer e `X_CLIENT_*`, `scope` `create.certificate` | 400, `41001 invalid_request`, `parameter_name` `scope` |
| `sandbox.api.pagseguro.com` | Bearer e `X_CLIENT_*`, sem `scope` | 400, `41001`, `parameter_name` `scope` |
| `sandbox.api.pagseguro.com` | Bearer e `X_CLIENT_*`, `grand_type` | 400, `41001`, `parameter_name` `grant_type` |
| `sandbox.api.pagseguro.com` | Bearer e `X_CLIENT_*`, `grant_type` desconhecido | 400, `41005 unsupported_grant_type` |
| `sandbox.api.pagseguro.com` | `Connect#challenge` da gem, com e sem `client_id` | `NotFound`, `41013 not_found_url` |
| `secure.sandbox.api.pagseguro.com` | com e sem `Authorization`, com `X_CLIENT_*` | conexão encerrada no TLS (`ECONNRESET`), sem certificado de cliente |

- A rota existe no host geral, e o Bearer da API é conferido nela: sem ele ou com um
  inválido, 401.
- O corpo da gem passa pela validação: os erros de `scope` e `grant_type` vêm antes do
  41013, que só aparece com o corpo certo. `create.certificate` e `grand_type` são
  recusados.
- O 41013 não muda com `X_CLIENT_*`, e nenhum 41014 a 41016 apareceu: a URL da chave não
  está cadastrada para a conta do token, então o PagBank nem a buscou. Nenhum challenge foi
  emitido: campos da resposta, decifração e validade seguem sem observação.
- `secure.*` não serve o token sem certificado de cliente. O host fixado não muda.

### Cadastro da URL da chave pública (2026-12-09)

- Remedição com o script [`connect_challenge.rb`](../script/homologacao/connect_challenge.rb):
  `POST /oauth2/token` cru e `Connect#challenge` com e sem `X_CLIENT_*` seguiram em 404
  `41013 not_found_url`. A gem levanta `NotFound` com `status` 404 e o código em `errors`.
  As chaves de cartão e de webhook já configuradas na conta não cadastram a URL do Connect.
- O endpoint da chave segue o guia `connect-challenge` (`GET`, `application/json`,
  `{"public_key", "created_at"}`), servido por
  [`connect_public_key.rb`](../script/homologacao/connect_public_key.rb) com o PEM com
  cabeçalhos; o `check` pela URL pública conferiu status, `Content-Type`, campos e a
  impressão digital da chave. Se o PEM for recusado, a alternativa é o base64 do SPKI.
- O formulário de cadastro do sandbox (Pipefy, linkado no guia) é compartilhado com outros
  pedidos ("Liberação 18x Checkout e Link / Connect Challenge / Desligamento 3DS e
  Liveness") e não tem opção Connect: "Selecione a API utilizada" oferece API PIX, API de
  Transferência e parcelamento em 18x. Escolhida **API de Transferência**, a que o guia liga
  ao challenge. Enviado em 2026-12-09; aguardando aprovação (até 2 dias úteis).
- Passo a passo para repetir (inclusive em produção) em [`HOMOLOGACAO.md`](HOMOLOGACAO.md).

## Cartão cifrado e cartões de teste (2026-12-06)

Leitura de [`criptografia-e-chave-publica`](https://developer.pagbank.com.br/docs/criptografia-e-chave-publica)
e de [`testar-sua-integracao-pagamentos-recorrentes`](https://developer.pagbank.com.br/reference/testar-sua-integracao-pagamentos-recorrentes):

- A cifragem é feita no navegador, com `PagSeguro.encryptCard` (script oficial do PagBank). A
  documentação não descreve o texto cifrado nem dá exemplo de servidor: a gem não cifra.
- A página cita `https://api.assinaturas.pagseguro.com` para criar a chave em produção:
  adotada como host de `:production` (P-1, decisão do mantenedor em 2026-12-06).
- Cartões de teste: aprovado `5555666677778884`, negado `5200489065784203`; CVV `123`,
  validade `12/2026`.

## Validação do W8 (2026-12-06)

Só leituras (`GET`), pela própria gem, com dados do sandbox. Escritas aguardam autorização
do mantenedor. Produção não testada.

Observado:

- Busca (P-6, D-8): o header `q` filtra (CPF/CNPJ e parte do nome), ignora caixa e aceita
  `offset`/`limit`; o filtro `reference_id` funciona, mas `result_set.total` vem sem filtro.
- `limit=1000` e `limit=100000` aceitos; o teto real segue desconhecido (10 registros).
- `GET /public-keys`: String Base64 de DER de chave RSA.
- Chave do webhook: `GET /public-keys?type=webhook` em `sandbox.api.pagseguro.com` devolveu
  **403** com o token de Assinaturas do sandbox (P-10). Causa achada depois: a rota é
  `/public-keys/webhook` (veja "Chave do webhook no sandbox").
- Assinaturas: 7 (6 `CANCELED`, 1 `ACTIVE`); `next_invoice_at` ausente nas canceladas.
  Faturas com `amount.value` e `occurrence` em todas; pagamento com `invoice.amount.value`.
- `GET /subscriptions/{id}` não tem `current_invoice` (P-16 só se vê no webhook).

Escritas autorizadas pelo mantenedor, no sandbox, com dados sintéticos e o cartão de teste
aprovado (cifrado no navegador):

- `POST /plans`: 201 com `id`, `status`, `name`, `amount`, `interval`, `trial`,
  `payment_method`, `editable` (P-17). A mesma chave repetida criou outro plano (D-9).
- `POST /customers` com `encrypted` e `security_code` String: o assinante foi criado
  (P-2, P-19), mas a chamada terminou em `NetworkError` com o `read_timeout` de 10 s. O
  desfecho só se soube pela listagem; a classe do erro não foi registrada. Confirma que o
  resultado depois de falha de rede é desconhecido.
- `PUT /customers/{id}/billing_info` com o array: 200 com o assinante (P-7).
- `POST /subscriptions` com `security_code` String: 201, `ACTIVE`, primeira fatura `PAID`.
- `POST /payments/{id}/refunds` com `amount`: 201, `status` `SUCCESS` (P-12).
- Busca por termo com acento: D-10 (P-18).
- Idempotência (P-9, D-9): com a mesma chave e o mesmo corpo, `POST /subscriptions` criou
  uma segunda assinatura (as duas canceladas depois); `POST /customers` devolveu 409 pelo
  `tax_id` repetido; o estorno repetido devolveu 400 "já estornado"; o segundo cancelamento
  devolveu 409 por status final. Nenhum erro de "chave em uso" apareceu.

Validação do P-21 e da concorrência (2026-12-06), no sandbox, com `reference_id` sintético
`p21-...`, um assinante e um plano que já existiam e o cartão de teste guardado. Todas as
assinaturas criadas foram canceladas (7):

- `create_or_find` com a lista vazia criou (ACTIVE); a listagem seguinte já a trazia com
  `reference_id` e `customer.id`, e um segundo `create_or_find` não enviou nada.
- `POST` com `read_timeout` de 1 ms: `NetworkError` (timeout) e o servidor **não** criou
  nada (não apareceu em 60 s); o `create_or_find` seguinte criou uma só.
- `POST` com `read_timeout` de 4 s (a criação leva cerca de 10 s): `NetworkError` (timeout),
  o servidor criou, a primeira listagem seguinte (cerca de 8 s depois do início) já a
  trazia e o `create_or_find` devolveu a existente (`created?` falso). É o caso do P-21.
- Quatro `create_or_find` simultâneos (threads) com o mesmo `reference_id` e a mesma chave:
  as quatro listagens viram zero e as quatro criaram. O `create_or_find` seguinte levantou
  `AmbiguousSubscription` com os quatro ids.
- `GET /subscriptions?reference_id=` (P-22): para cada um dos 13 `reference_id` do sandbox, o
  filtro devolveu exatamente as assinaturas da listagem completa, com `total` filtrado
  (1, 2 e 4); com `limit=2`, `offset` 0 e 1 trouxeram 2 + 2 e o 2 veio vazio, sem repetir.
  Casa por **trecho** (o valor sem a primeira ou sem a última letra, ou só `p21-c-`,
  trouxe as mesmas 4), diferencia caixa, devolve `CANCELED` e, com o valor vazio, devolve
  tudo (17). Espaço, `%`, `&`, `+`, `/`, `:`, `#` e acento dão 400 ("letras, números e
  pontuação básica, sem espaço"); `.`, `_` e `-` passam. O `POST /subscriptions` recusa o
  mesmo conjunto, com a mesma mensagem e antes de criar. Valor de 66 caracteres: 0 itens,
  sem erro.

Planos (2026-12-06, sandbox, 9 planos criados e inativados; plano não tem exclusão): o
`reference_id` é opcional, volta na resposta e **não é único** (mesma chave e mesmo corpo
deram 3 planos com o mesmo `reference_id`; 4 threads deram 4). `GET /plans` existe: chave
`plans`, `result_set` com `total`, `offset` e `limit`, filtro `reference_id` que casa por
trecho e diferencia caixa, e devolve também `INACTIVE`. Os caracteres aceitos **não** são
os das assinaturas (medição da issue #61, abaixo). Com
`read_timeout` curto o `POST` deu `NetworkError`, o servidor criou e o plano já aparecia
na consulta seguinte. Plano sem `reference_id` não tem o que reconciliar (o `name` também
repete). A gem reconcilia planos por `plans.create_or_find` (`ESPECIFICACAO.md` §5).

### Medição da issue #61: planos (sandbox, 2026-12-06)

Escritas autorizadas pelo mantenedor, só no sandbox, com dados sintéticos e `reference_id`
com prefixo de teste. 14 planos criados, todos inativados no fim (conferido pela listagem);
nenhuma assinatura criada. Páginas lidas no mesmo dia: `criar-plano`, `listar-planos`,
`inativar-plano`, `alterar-plano` ([`REFERENCIAS.md`](REFERENCIAS.md)).

- **Caracteres em `POST /plans`.** Aceitos: letras minúsculas e maiúsculas, dígitos, `-` e
  `_` (o `reference_id` volta igual ao enviado). Recusados com 400 `invalid_parameter`
  ("It cannot be blank, and it must not contain space characters."): espaço, `.`, `%`,
  `&`, `+`, `/`, `:`, `#` e acento. Mais de 65 caracteres: 400
  `invalid_string_max_length`. **Difere das assinaturas**, em que `.` passa: um
  `reference_id` com `.` vale em `POST /subscriptions` e é recusado em `POST /plans`. A
  página `criar-plano` só diz "string, máx. 65".
- **Caracteres no filtro de `GET /plans`.** Com a query codificada pela gem
  (`URI.encode_www_form`, espaço como `+`), os valores recusados na criação devolveram 0
  itens e `total` 0, **sem 400**; nas assinaturas o filtro responde 400. O registro
  anterior ("400 com espaço" no filtro de planos) não foi reproduzido; a codificação usada
  nele não ficou registrada. Valor aceito na criação é achado pelo filtro com o mesmo valor
  (1 de 1 para `_`, maiúscula e dígitos). O filtro diferencia caixa (o valor em maiúsculas
  devolveu 0) e casa por trecho (sem a última letra, achou o plano).
- **Equivalência.** Listagem completa: 26 planos (16 `ACTIVE`, 10 `INACTIVE`), 6 sem
  `reference_id`. Para cada um dos 11 `reference_id` distintos, o filtro (todas as páginas)
  devolveu exatamente os planos cujo `reference_id` contém o valor, com `result_set.total`
  igual à quantidade.
- **Paginação filtrada.** 5 planos com o mesmo `reference_id`, `limit=2`: `offset` 0, 1, 2
  e 3 trouxeram 2, 2, 1 e 0 itens, sem repetição, `total` 5 em todas; o `result_set` repete
  o `reference_id` pedido. Confirma `offset` como número de página (D-6) também em planos.
  O teto de `limit` segue aberto (P-3).
- **Plano `INACTIVE` em `POST /subscriptions`.** 422, `error` `inactivated_plan`,
  `parameter_name` nulo ("Its plan has been inactivated. Please check other plans in
  use."), e nenhuma assinatura criada (a listagem pelo `reference_id` dela deu 0). A gem
  levanta esse 422 como `PagBankSDK::Unprocessable` (D-11, issue #66). `PUT /plans/{id}/inactivate`
  respondeu 2xx com corpo vazio (a página mostra `{}`).
- **Conferência do corpo.** Resposta do `POST` e itens da listagem têm `amount`,
  `created_at`, `editable`, `id`, `interval`, `links`, `name`, `payment_method`,
  `reference_id`, `status`, `trial`, `updated_at`. Dois planos com o mesmo `reference_id`,
  `amount.value` 100 e 200 e `name` diferentes, voltaram os dois no filtro, cada um com os
  próprios `amount.value`, `name` e `interval`: dá para conferir o corpo do achado.
- **`PUT /plans/{id}`** (plano com `editable` `true`, o padrão). Com `reference_id`, `name`,
  `description`, `amount` e `interval`: 2xx com o plano alterado. Trocar o `reference_id`
  **move** o plano: o filtro pelo valor antigo deixa de achá-lo. `status` `INACTIVE` inativa
  e `status` `ACTIVE` **reativa** um plano inativo. Um `PUT` só com `name` foi aceito e
  manteve `reference_id`, `amount` e `status`, embora a página marque `reference_id`, `name`
  e `description` como obrigatórios.
- **Latência e visibilidade.** `POST /plans` levou de 2,6 a 2,7 s (4 medidas). Com
  `read_timeout` de 1,78 s, duas rodadas: `NetworkError` com `timeout?` verdadeiro, o
  servidor criou e a primeira consulta ao filtro já trazia o plano (cerca de 5 s depois do
  início do `POST`, contando a própria consulta).
- **Plano sem `reference_id`.** O campo não vem na resposta nem na listagem (chave
  ausente, não `null`). O filtro `reference_id=` vazio devolveu 20 planos, só os que têm
  `reference_id`, e não o plano sem ele (nas assinaturas o filtro vazio devolve tudo). Não
  há como reconciliar esse plano: o `name` repete e nenhum filtro o isola.

Segue aberto (issue #67), com o motivo: produção (nada testado lá); `PUT /plans/{id}/activate` (o link
aparece, a página não foi lida nem chamada); `PUT` em plano com `editable` `false` (não
criado nesta rodada); plano criado fora da API (painel ou importação) com `.` ou outro
caractere recusado no `POST`, que o filtro não acharia sem erro (não há como criar pela
API); teto de `limit` (P-3, 29 planos no sandbox).

Duração das chamadas (2026-12-06, sandbox, issue #52; `read_timeout` de 60 s para medir,
dados sintéticos, as três assinaturas de teste estornadas e canceladas):

| Chamada | Duração |
|---|---|
| `GET /customers`, `GET /subscriptions` (leitura, 6 medidas) | 2,8 a 3,7 s |
| `POST /subscriptions` (3 medidas) | 4,2 a 5,9 s (na sessão anterior, cerca de 10 s) |
| `POST /payments/{id}/refunds` (3 medidas) | 3,6 a 3,8 s |
| `PUT /subscriptions/{id}/cancel` (3 medidas) | 3,0 a 3,2 s |

Com `read_timeout` de 1 s uma leitura levantou `NetworkError` com `timeout?` verdadeiro e
mensagem `network error (Net::ReadTimeout)`. O `POST /customers` com cartão (o que passou de
10 s) não foi repetido: o cartão cifrado vem do navegador. A latência varia mais de uma
sessão para outra (4 a 10 s na criação de assinatura) do que dentro dela, então o padrão da
gem passou a 30 s. Produção não testada.

Segue aberto, com o motivo:

| Pendências | O que falta para validar |
|---|---|
| P-3 | mais de 100 registros no sandbox |
| P-23 | leitura no sandbox com o token do mantenedor (agentes não leem `.env` nem chamam a API) |
| P-10 (chave) | host de produção: nenhuma página o dá, e agentes não chamam produção; depois da 1.0, pelo mantenedor (decisão de 2026-12-06) |
| P-8 (criação), P-15 | `PUT /public-keys`: pode rotacionar a chave do sandbox; só com autorização à parte |
| P-11 | Connect: aprovação do cadastro da URL da chave pública para a conta do token do sandbox (enviado em 2026-12-09; sem ela, 404 `41013`); a validade só se mede com `POST /certificates`, escrita que precisa de autorização à parte |
| P-1, P-5, P-20 | confirmação de produção (sandbox conferido: faturas e assinaturas com os campos lidos); depois da 1.0, pelo mantenedor (decisão de 2026-12-06) |
| P-14 | conta de pessoa física |
| P-24 | escrita no sandbox (criar um plano sem `interval` e inativá-lo), com autorização do mantenedor |

## Observado no sandbox em 2026-12-05

Somente leitura, em `sandbox.api.assinaturas.pagseguro.com`. Produção não testada.

- `GET /subscriptions` pagina como `/customers`; chave `subscriptions`.
- `GET /invoices/{id}/payments`: chave `payments`, com `result_set.total`. `offset`/`limit` não testados; a doc não os prevê.
- Fatura: `amount`, `created_at`, `customer`, `id`, `items`, `links`, `occurrence`, `plan`, `status`, `subscription`, `updated_at`.
- `GET /subscriptions/{id}`: `amount`, `billing_cycle`, `created_at`, `customer`, `id`, `links`, `next_invoice_at`, `payment_method`, `plan`, `pro_rata`, `reference_id`, `split_enabled`, `status`, `updated_at`.
- Assinatura inexistente: 404, `subscription_not_found`, `parameter_name` `subscription_id`.

## Escrita observada no sandbox em 2026-12-05

Um cancelamento autorizado pelo mantenedor, com assinatura descartável. Produção não testada.

- `PUT /subscriptions/{id}/cancel` sem corpo, em Ruby 3.3.7: 204 sem corpo (P-15).
