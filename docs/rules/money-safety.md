# Segurança do dinheiro

### Não mude a derivação da chave de idempotência

**Por quê**: chave diferente para a mesma operação vira cobrança ou estorno em dobro num retry.

**Como aplicar**: UUID v5 (RFC 4122, namespace convertido para 16 bytes), partes unidas por `:`, sem hífen. Mesmos vetores de `docs/ESPECIFICACAO.md` §6.

**Como verificar**: a spec de `PagBankSDK::IdempotencyKey` fixa os vetores literais.

### Nunca repita requisição automaticamente

**Por quê**: `net/http` repete `GET`, `PUT` e `DELETE` uma vez por padrão; `PUT` aqui cancela assinatura e troca cartão.

**Como aplicar**: `http.max_retries = 0` em toda conexão. Retry é decisão do consumidor.

**Como verificar**: spec do transporte confere `max_retries` e uma única requisição após timeout.

### Entregue listagem completa ou erro

**Por quê**: lista parcial já fez cliente pagante parecer "sem cadastro".

**Como aplicar**: as proteções de `docs/ESPECIFICACAO.md` §7, inclusive a conferência com `result_set.total`.

**Como verificar**: specs da paginação, um caso por proteção.

### Trate qualquer 2xx como sucesso ao cancelar, estornar ou trocar cartão

**Por quê**: revisão da especificação inicial: exigir `id` no corpo faria um cancelamento aceito (200 `{}`) virar erro, com o consumidor registrando o contrário do PagBank.

**Como aplicar**: `docs/ESPECIFICACAO.md` §4; só criações e leituras levantam `InvalidResponse`.

**Como verificar**: spec de cada um dos três com corpo vazio, `{}` e ilegível (a escrever no W3 e no W5).
