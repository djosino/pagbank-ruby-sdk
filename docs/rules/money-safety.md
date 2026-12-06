# Segurança do dinheiro

### Não mude a derivação da chave de idempotência

**Por quê**: chave diferente para a mesma operação vira cobrança ou estorno em dobro num retry.

**Como aplicar**: UUID v5 (RFC 4122, namespace convertido para 16 bytes), partes unidas por `:`, sem hífen. Mesmos vetores de `docs/ESPECIFICACAO.md` §6.

**Como verificar**: `spec/pagbank_sdk/idempotency_key_spec.rb` fixa os vetores literais.

### Não presuma que o PagBank deduplica a chave de idempotência

**Por quê**: no sandbox, a mesma chave e o mesmo corpo criaram dois planos e duas assinaturas, ambas com o mesmo `reference_id` (D-9). A premissa de que a chave basta vinha só da documentação.

**Como aplicar**: a gem deriva a chave igual, mas o consumidor reconcilia antes de repetir uma escrita (README, "Idempotência"). Não escreva que a chave "evita" duplicidade; o que protege assinante, estorno e cancelamento é a regra de negócio do PagBank. Para assinatura, o caminho é `subscriptions.create_or_find` (regra abaixo).

**Como verificar**: revisão do PR confere `docs/PENDENCIAS-PAGBANK.md` (D-9); a prova no sandbox é registrada lá.

### Repita a criação de assinatura só por `create_or_find`

**Por quê**: a mesma chave e o mesmo corpo criaram duas assinaturas no sandbox (D-9), e o `reference_id` não é único. Repetir `create` depois de `NetworkError`, `ServerError` ou `InvalidResponse` pode cobrar duas vezes (issue #51).

**Como aplicar**: reconcilie pela listagem **completa** do filtro `reference_id` (todas as páginas, conferida com o `total`), nunca por uma página de busca nem pela chave. O filtro casa por trecho: compare `reference_id` por igualdade exata na gem e nunca confie que ele devolve só o igual. `create_or_find` só cria com zero achadas, devolve a única do mesmo `customer.id` e levanta `AmbiguousSubscription` nos outros casos, sem `POST`. Lista parcial é `IncompleteListing` (nunca prova de ausência) e nenhuma requisição é repetida pela gem. Chamadas simultâneas com o mesmo `reference_id` (no sandbox, 4 threads criaram 4) e um possível atraso da listagem em produção (P-21) são risco que continua com o consumidor; não prometa o contrário na documentação.

**Como verificar**: `spec/pagbank_sdk/resources/subscriptions_spec.rb`, grupo `#create_or_find`: um exemplo por proteção, inclusive o filtro em toda página e a igualdade exata com itens que só contêm o valor.

### Não deixe o `read_timeout` padrão curto demais para uma escrita

**Por quê**: no sandbox, um `POST /customers` com cartão estourou os 10 s do padrão e o assinante foi criado (issue #52). Timeout curto não evita a escrita, só faz a gem perder o resultado.

**Como aplicar**: o `read_timeout` padrão do `Client` é 30 s (`Client::DEFAULT_READ_TIMEOUT`). Reduzi-lo exige medida no sandbox registrada em `docs/PENDENCIAS-PAGBANK.md`.

**Como verificar**: `spec/pagbank_sdk/transport_spec.rb`, "waits 30 s for an answer by default".

### Nunca repita requisição automaticamente

**Por quê**: `net/http` repete `GET`, `PUT` e `DELETE` uma vez por padrão; `PUT` aqui cancela assinatura e troca cartão.

**Como aplicar**: `http.max_retries = 0` em toda conexão. Retry é decisão do consumidor.

**Como verificar**: `spec/pagbank_sdk/transport_spec.rb` confere `max_retries` e uma única requisição após timeout.

### Entregue listagem completa ou erro

**Por quê**: lista parcial já fez cliente pagante parecer "sem cadastro".

**Como aplicar**: as proteções de `docs/ESPECIFICACAO.md` §7, inclusive a conferência com `result_set.total`.

**Como verificar**: `spec/pagbank_sdk/pagination_spec.rb`, um grupo por proteção.

### Na dúvida sobre o fim da lista, levante

**Por quê**: no W4, a §7 não dizia o que fazer com item sem `id` (todos virariam um só) nem com um `total` que some ou diminui entre páginas; seguir em frente entregaria lista parcial.

**Como aplicar**: item sem `id` e `total` ilegível levantam `IncompleteListing`; vale o maior `total` já visto. Listagem paginada nova usa `Resources::Base#paginate`; sem paginação na documentação, `Pagination#single_page`.

**Como verificar**: `spec/pagbank_sdk/pagination_spec.rb`.

### Não confie só no `total` para dizer que a lista está completa

**Por quê**: revisão do W4: um `total` menor que o recebido encerrava a listagem, e uma remoção durante a varredura pulava um registro com o `total` ainda batendo.

**Como aplicar**: mais ids que o `total` levanta; ao terminar, releia as páginas anteriores e levante se mudaram (§7, itens 9 e 10).

**Como verificar**: `spec/pagbank_sdk/pagination_spec.rb`, grupos "total below the items received" e "listing changed while being read".

### Trate `offset` como número de página

**Por quê**: a especificação inicial lia como índice de registro; a doc diz "número da página" e o sandbox confirmou (2026-12-05). `offset=100` volta vazio e a lista sai parcial em silêncio.

**Como aplicar**: `offset` 0, 1, 2… com `limit` fixo, conferindo `result_set.total` (D-6).

**Como verificar**: `spec/pagbank_sdk/pagination_spec.rb`, `offset=1` na segunda requisição.

### Trate qualquer 2xx como sucesso ao cancelar, estornar ou trocar cartão

**Por quê**: revisão da especificação inicial: exigir `id` no corpo faria um cancelamento aceito (200 `{}`) virar erro, com o consumidor registrando o contrário do PagBank.

**Como aplicar**: `docs/ESPECIFICACAO.md` §4; só criações e leituras levantam `InvalidResponse`.

**Como verificar**: spec de cada um dos três com corpo vazio, `{}` e ilegível: troca de cartão em `spec/pagbank_sdk/resources/customers_spec.rb`; cancelamento em `subscriptions_spec.rb` e estorno em `payments_spec.rb`, na mesma pasta.
