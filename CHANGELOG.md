# Changelog

Formato [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/); versões em
[SemVer](https://semver.org/lang/pt-BR/).

## [Unreleased]

### Adicionado

- `Client`: `environment: :production` usa `https://api.assinaturas.pagseguro.com`, host
  que a página `criptografia-e-chave-publica` indica para produção (P-1). Antes, produção
  exigia `base_url`, que continua sobrescrevendo o ambiente. Host ainda não observado em
  requisição real.

### Corrigido

- `Webhook.fetch_public_key`: pedia `GET /public-keys?type=webhook`, a forma de
  `validacao-de-autenticidade`, e o sandbox respondia 403 com qualquer token, porque essa
  rota não existe. Agora pede `GET /public-keys/webhook`, como em `consultar-chave-publica`;
  no sandbox devolveu a chave EC `prime256v1` (issue #54). Produção segue exigindo
  `base_url`.
- `client.subscriptions.create_or_find`: repetir `subscriptions.create` depois de falha
  podia duplicar a assinatura, porque a chave de idempotência não deduplica e o
  `reference_id` não é único (D-9). O método lista todas as assinaturas e só cria se
  nenhuma tiver o `reference_id`; devolve `SubscriptionResult` (`subscription`, `created?`)
  e levanta `AmbiguousSubscription` quando há mais de uma ou a única é de outro assinante.
  Não protege chamadas simultâneas (no sandbox, 4 threads com o mesmo `reference_id` e a
  mesma chave criaram 4 assinaturas). Validado no sandbox: depois de um timeout em que o
  servidor criou a assinatura, a listagem seguinte já a trazia (P-21); produção não testada.
- `client.plans.create_or_find`: repetir `plans.create` depois de falha podia duplicar o
  plano (D-9; no sandbox, a mesma chave e o mesmo corpo criaram três planos). O método lista
  os planos do filtro `reference_id` (todas as páginas), compara o `reference_id` por
  igualdade exata e só cria se nenhum for igual; devolve `PlanResult` (`plan`, `created?`).
  Um achado, inclusive `INACTIVE`, só é devolvido com o mesmo `amount.value` e o mesmo
  `interval` (omitido vale `MONTH` e 1, padrões da página; P-24); com outro valor ou mais de
  um, levanta `AmbiguousPlan` sem `POST`. Exige `reference_id` (até 65) e `amount.value`
  inteiro. Mesmos limites das assinaturas: chamadas simultâneas não são protegidas e
  produção não foi testada (issue #61).

- `Connect`: `client_id` e `client_secret` inválidos (vazios, com espaço ou quebra de linha,
  não String) levantam `ArgumentError` em `new`.
- `Connect`: chave RSA com menos de 2048 bits é recusada em `new`, `decrypt` e
  `public_key_for`.
- `Connect#challenge`: resposta inutilizável gera erro com `status`, e o `on_request`
  registra o `error_message` em vez de sucesso.
- `Webhook.fetch_public_key`: `public_key` que não seja String levanta `InvalidResponse`.
- `Webhook.valid_signature?`: chave EC privada como `public_key` devolve `false`.
- Payload que gera JSON inválido (`to_json` próprio) levanta `InvalidInput` sem citar o
  conteúdo, em vez de `JSON::ParserError` com trecho do corpo.

### Alterado

- `Webhook::Event#initial_payment_approved?` deixa de ser `[ASSUMPTION]`: o caminho
  `resource.current_invoice.payments[].status`, ausente do exemplo da documentação, veio
  em notificação real do sandbox, `APPROVED` com `ACTIVE` e `DENIED` com `OVERDUE` (P-16,
  issue #58). O `x-payload-signature` chegou em todas as notificações de Assinaturas, com
  uma assinatura válida para `Webhook.valid_signature?` (P-10). A recorrência negada chega
  como `subscription.recurrence` com `OVERDUE` e `DENIED`, e a retentativa da primeira
  cobrança negada repete o `subscription.initial` (P-13; README, "Leia o evento"). Sem
  mudança de código.
- Erros: `AmbiguousMatch` é a nova base de `AmbiguousSubscription` e `AmbiguousPlan`, com
  `ids`. Quem captura `AmbiguousSubscription` não precisa mudar nada.
- `Plan` ganha os leitores `reference_id`, `status` e `amount_cents` (`amount.value`).
- Erros: o HTTP 422 levanta `PagBankSDK::Unprocessable` (`< Error`) em vez da base
  `PagBankSDK::Error`. No sandbox, `POST /subscriptions` com plano `INACTIVE` responde 422
  `inactivated_plan` e nada é criado: é recusa, não resultado desconhecido (D-11). Não é
  `ValidationError`, porque não aponta campo; `rescue PagBankSDK::Error` continua
  capturando (issue #66).
- `Connect#challenge`, só documentação (o comportamento não muda): no sandbox, o Bearer do
  token da API é conferido em `/oauth2/token` e o corpo da gem passa pela validação. Sem a
  URL da chave pública cadastrada para a conta, a resposta é 404 `41013 not_found_url`,
  levantado como `NotFound` com o código na mensagem. O README passa a indicar a chamada
  seguinte (`POST /certificates` com `X_CHALLENGE`). Campos da resposta e validade seguem
  sem observação (P-11, issue #55).

- `Client`: o `read_timeout` padrão passa de 10 s para 30 s. No sandbox, uma criação de
  assinante com cartão terminou em `NetworkError` (`Net::ReadTimeout`) com 10 s e o
  assinante **foi criado**; as escritas levaram de 3 a 10 s. O desfecho depois de
  `NetworkError` em escrita continua desconhecido: reconcilie antes de repetir. Quem fixa
  `read_timeout:` não muda. `Connect` e `Webhook.fetch_public_key` seguem com 10 s.
- `client.subscriptions.create_or_find` passa a pedir `GET /subscriptions?reference_id=` em
  vez de listar todas as assinaturas: normalmente uma requisição em vez de uma por página
  de 100. A comparação continua exata e feita na gem, porque o filtro do PagBank casa por
  trecho e diferencia caixa; a paginação e a conferência com o `total` são as mesmas.
  Validado no sandbox contra a listagem completa (P-22); produção não testada.
- `client.customers.search` remove as marcas de acento do termo antes de enviar: o sandbox
  não acha `José`, mas acha `Jose`. O termo digitado e o enviado são apagados do
  `on_request` e dos erros.
- `client.customers.search_by_reference_id` devolve `total` sempre `nil`. Com
  `reference_id`, o `result_set.total` do PagBank conta todos os assinantes, não os
  encontrados (no sandbox, 10 com 1 item; D-8), e a gem o repassava como se fosse a
  quantidade de achados. Conte `items`. `customers.search` continua devolvendo o total.
- Documentação: especificação, pendências, referências e workflows descrevem o contrato da
  gem e o comportamento observado (ambiente e data), sem depender de uma aplicação
  específica. Nenhum comportamento da gem mudou.

### Adicionado

- Validado no sandbox: `security_code` String (também junto de `encrypted`), troca de cartão
  com corpo array, estorno com `amount` e `POST /plans` com `id` na resposta. Divergências:
  a mesma chave de idempotência criou outro plano e outra assinatura (D-9) e termo com
  acento não acha nada na busca de assinantes (D-10).
- README completo: instalação, erros, idempotência, observabilidade, dados sensíveis,
  guarda da chave pública do webhook, assinatura inválida e o que não foi confirmado.
- `PagBankSDK::Client`: token, `environment` ou `base_url` (só `https`), timeouts, `logger`
  e `on_request`; sem retry e sem seguir redirect.
- Erros tipados sob `PagBankSDK::Error`, com `status`, `body`, `errors` e `fields`.
- Gancho `on_request` com cartão e dado pessoal já mascarados; o CVV é apagado mesmo
  quando a API o repete sob outra chave.
- `PagBankSDK::IdempotencyKey.for`: chave determinística (UUID v5 sem hífens). O
  `idempotency_namespace` do cliente precisa ser um UUID.
- Objetos de leitura `Plan`, `Customer`, `Subscription`, `Invoice`, `Payment` e `Refund`,
  constantes em `PagBankSDK::Status` e `PagBankSDK::Card.security_code`.
- `PagBankSDK::Webhook`: `parse` do evento, constantes em `Events`, `valid_signature?` do
  `x-payload-signature` e `fetch_public_key`.
- `PagBankSDK::Connect`: `#challenge` (token e challenge já decifrado, sem cache),
  `.decrypt` (RSA-OAEP SHA-256) e `.public_key_for`. `X_CLIENT_SECRET` ecoado pela API é
  mascarado.
- `client.plans.create`: cria plano, com idempotência opcional.
- `client.customers.create` e `client.customers.update_billing_info`: criam assinante e
  trocam o cartão, com idempotência obrigatória. Na troca, qualquer 2xx é sucesso.
  `security_code` que não seja String de 3 ou 4 dígitos levanta `InvalidInput`,
  conferido no JSON a enviar.
- `client.public_keys.fetch` e `client.public_keys.create`: leem e criam a chave pública
  de criptografia do cartão.
- `client.customers.each` e `.all`: listagem completa; `IncompleteListing` quando não dá
  para garantir, inclusive com `total` menor que o recebido ou lista alterada durante a
  leitura (as páginas anteriores são relidas).
- `client.customers.search` e `.search_by_reference_id`: uma página em `PagBankSDK::SearchResult`; o termo é apagado do
  `on_request` e dos erros com qualquer tamanho.
- `client.subscriptions.create`, `.find`, `.each`, `.all`, `.cancel` e `.invoices`:
  criação e cancelamento com idempotência obrigatória (chave de até 64 no cancelamento,
  que aceita qualquer 2xx); listagens completas ou erro. `security_code` que não seja
  String de 3 ou 4 dígitos levanta `InvalidInput`.
- `client.invoices.payments`: pagamentos da fatura, com `IncompleteListing` quando
  `result_set.total` falta ou passa do recebido.
- `client.payments.refund`: estorno total, com idempotência obrigatória; qualquer 2xx é
  sucesso.
