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
| D-4 | Envelope do webhook | `env`, `event`, `resource`, `links` | id em `resource.id` (2026-10-20) |
| D-5 | Primeira cobrança | evento `subscription.initial` | chega também com `OVERDUE` + `DENIED`; só `ACTIVE` + `APPROVED` confirma |
| D-6 | `offset` nas listagens | "Número da página que deseja consultar [...] igual ou maior que zero, representando o deslocamento da página desejada" | confirma o **número da página**, a partir de 0: com `limit=2`, `offset=1` traz o 3º e o 4º itens (sandbox, 2026-12-05) |
| D-7 | `result_set` | `total` documentado em assinantes e pagamentos da fatura | `customers` e `subscriptions` enviam `total`, `offset`, `limit`; `invoices` e `payments` só `total` (sandbox, 2026-12-05) |
| D-8 | `total` da busca por `reference_id` | `result_set.total` da listagem de assinantes | com `reference_id` o `total` vem sem filtro: 10, com 1 item (sandbox, 2026-12-06) |

## Abertas

| # | Assunto | Escolha atual | O que confirmar |
|---|---|---|---|
| P-1 | URL de produção de Assinaturas | não fixada; exige `base_url` | host oficial (página "Ambientes disponíveis") |
| P-2 | `security_code` | enviado como String; a gem recusa o que não for String de 3 ou 4 dígitos | o schema de `criar-assinante`, `alterar-dados-de-pagamento-do-assinante` e `criar-assinatura` diz integer; se a String é aceita |
| P-3 | Máximo de `limit` (o `offset` está resolvido em D-6) | `limit=100` | `limit=1000` e `limit=100000` são aceitos (o `result_set.limit` repete o valor), mas o sandbox tinha só 10 registros: o teto real é desconhecido. Não afeta a completude, conferida por `total` e página vazia |
| P-5 | Campos das faturas | chave `invoices`, campo `occurrence` (observados no sandbox, 2026-12-05) | sem schema na doc; falta confirmar em produção e se o valor é `amount.value` |
| P-7 | `PUT /customers/{id}/billing_info` | corpo é o array | a página mostra o array sob `RAW_BODY` (convenção do ReadMe para corpo na raiz, `[ASSUMPTION]`), sem exemplo de requisição |
| P-8 | `/public-keys` | `GET` lê (observado em 2026-12-06: Base64 de DER de uma chave RSA) (página `consultar-chave-publica-pagamento-recorrente`: `public_key`, `created_at`; observado: `public_key`, `links`), `PUT` sem corpo cria | se o `PUT` rotaciona a chave (a página não diz) |
| P-9 | Reuso da chave de idempotência | 409 vira `Conflict` | a doc de cancelamento e estorno informa validade de 48 h; falta o código de erro na API de Assinaturas |
| P-10 | Assinatura do webhook | verificada conforme a doc; o app ainda não usa | se o header chega em Assinaturas, a curva, o host de produção da chave (`GET /public-keys?type=webhook` em `sandbox.api.pagseguro.com`) |
| P-11 | Connect challenge | Bearer do `api_token`; resposta com `access_token` e `challenge` (referência `obter-access-token`); `grant_type` como na referência (o guia escreve `grand_type`); validade não controlada pela gem (guia: 30 s; exemplo da referência: `expires_in` 300). Host fixo, por decisão do mantenedor (2026-12-05): `sandbox.api.pagseguro.com` / `api.pagseguro.com` | se o Bearer vale em `/oauth2/token`, como token e challenge entram na chamada seguinte, a validade real. As páginas divergem sobre o host (não é pendência de escolha): [`connect-challenge`](https://developer.pagbank.com.br/docs/connect-challenge) liga o challenge à API de Transferência; [`ambientes-disponiveis`](https://developer.pagbank.com.br/docs/ambientes-disponiveis) põe Transferência em `secure.*`; [`obter-access-token`](https://developer.pagbank.com.br/reference/obter-access-token) lista só `sandbox.api.pagseguro.com` |
| P-12 | Estorno | envia `amount` com o valor total | a doc diz que `amount` pode ser omitido, o schema exige `value`; 200 ou 201 |
| P-13 | Eventos de cobrança recorrente | `subscription.activated` / `.recurrence` | forma do payload quando a cobrança é negada |
| P-14 | Conta PF | não suportada | a doc diz que a API é só para PJ (401/403) |
| P-15 | `Content-Type` em `PUT` sem corpo | a gem não define; no Ruby 3.3 o `net/http` acrescenta `application/x-www-form-urlencoded` | se `public_keys.create` (W8) é aceito assim; o cancelamento foi aceito no sandbox (2026-12-05) |
| P-16 | Pagamento no `subscription.initial` | lê `resource.current_invoice.payments[].status` | o exemplo da página de webhooks não traz `current_invoice`; confirmar o caminho em um payload real |
| P-17 | Resposta de `POST /plans` | exige `id`, como no `objeto-plano`; sem ele, `InvalidResponse` | a página `criar-plano` documenta o 200 como `{}`; confirmar o corpo real e o status |
| P-18 | envia o termo como veio, inclusive com acento no header | se um termo com acento é encontrado (o sandbox não tinha nome com acento); a codificação do header não é documentada |
| P-19 | `security_code` junto de `encrypted` | a gem aceita e o README orienta enviar os dois | `criar-assinante` e `alterar-dados-de-pagamento-do-assinante` dizem que, com `encrypted`, "nenhum outro parâmetro deverá ser enviado", mas também descrevem `security_code` como obrigatório |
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

## Validação do W8 (2026-12-06)

Só leituras (`GET`), pela própria gem, com dados do sandbox. Escritas aguardam autorização
do mantenedor. Produção não testada.

Observado:

- Busca (P-6, D-8): o header `q` filtra (CPF/CNPJ e parte do nome), ignora caixa e aceita
  `offset`/`limit`; o filtro `reference_id` funciona, mas `result_set.total` vem sem filtro.
- `limit=1000` e `limit=100000` aceitos; o teto real segue desconhecido (10 registros).
- `GET /public-keys`: String Base64 de DER de chave RSA.
- Chave do webhook: `GET /public-keys?type=webhook` em `sandbox.api.pagseguro.com` devolveu
  **403** com o token de Assinaturas do sandbox (P-10). Falta saber se o token precisa de
  outro escopo.
- Assinaturas: 7 (6 `CANCELED`, 1 `ACTIVE`); `next_invoice_at` ausente nas canceladas.
  Faturas com `amount.value` e `occurrence` em todas; pagamento com `invoice.amount.value`.
- `GET /subscriptions/{id}` não tem `current_invoice` (P-16 só se vê no webhook).

Segue aberto, com o motivo:

| Pendências | O que falta para validar |
|---|---|
| P-18 (acento) | assinante com acento no nome: exige criar um (escrita) |
| P-3 | mais de 100 registros no sandbox |
| P-10 (chave) | escopo do token para `type=webhook` |
| P-2, P-7, P-8 (criação), P-9, P-11, P-12, P-15, P-17, P-19 | escritas, com autorização do mantenedor |
| P-10 (header), P-13, P-16 | notificação real em uma URL pública cadastrada |
| P-1, P-5, P-20 | confirmação de produção (sandbox conferido: faturas e assinaturas com os campos lidos) |
| P-14 | conta de pessoa física |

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
