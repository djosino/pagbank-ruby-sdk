# Débitos conhecidos

O que falta e o efeito hoje. Pago o débito, a linha sai no mesmo PR.

| Débito | Efeito | Onde resolve |
|---|---|---|
| Premissas da API não testadas no sandbox | a especificação pode estar errada | [`PENDENCIAS-PAGBANK.md`](PENDENCIAS-PAGBANK.md). Paginação confirmada só no sandbox; teto de `limit` desconhecido |
| Releitura das páginas não elimina a corrida da paginação por `offset` | registro alterado durante a varredura ainda pode ficar de fora | a API não documenta cursor nem ordenação |
| Workflow de release nunca rodou | `release.yml` sem prova real | primeiro release ([`CONFIGURACAO-GITHUB.md`](CONFIGURACAO-GITHUB.md)) |
| TODO: confirmar `resource.current_invoice.payments` em payload real (P-16) | `initial_payment_approved?` pode devolver sempre `false` | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar a assinatura do webhook em notificação real (P-10) | header não observado em notificação; host de produção da chave sem fonte (no sandbox, a chave é EC `prime256v1`) | notificação: antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md); host de produção da chave: depois da 1.0, pelo mantenedor (decisão de 2026-12-06) |
| TODO: ler uma resposta real do Connect challenge no sandbox (P-11) | Bearer, corpo e host já observados (2026-12-07); os campos da resposta, a decifração e a validade não, porque o sandbox responde 404 `41013` sem a URL da chave pública cadastrada para a conta. `read_result` pode levantar `InvalidResponse` se os nomes diferirem da referência | depois que o mantenedor cadastrar a URL (formulário do sandbox, até 2 dias úteis); a validade só com `POST /certificates`, escrita autorizada à parte |
| TODO: validar `public_keys.create` (P-8, P-15) | rotação desconhecida; o `PUT` sem corpo pode ser recusado | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: confirmar em produção os campos das faturas (P-5) | `invoices` pode levantar sempre; `amount_cents` pode vir `nil` | depois da 1.0, pelo mantenedor (decisão de 2026-12-06) |
| `subscriptions.create_or_find` e `plans.create_or_find` não protegem chamadas simultâneas com o mesmo `reference_id` | as duas listagens veem zero e as duas criam (no sandbox, 4 threads criaram 4 assinaturas e 4 planos) | o PagBank não tem índice único nem chave que deduplique (D-9); a serialização é do consumidor (README) |
| TODO: confirmar em produção que a assinatura e o plano recém-criados aparecem na listagem (P-21) e que o filtro `reference_id` os traz (P-22) | `subscriptions.create_or_find` e `plans.create_or_find` logo após uma falha podem não achá-los e duplicar; se o filtro não valesse para objetos criados pela API, também | depois da 1.0, pelo mantenedor (decisão de 2026-12-06); no sandbox apareceu em segundos |
| TODO: confirmar o host de produção de Assinaturas em requisição real (P-1) | se a página de criptografia estiver errada, `:production` falha na conexão em toda chamada | depois da 1.0, pelo mantenedor (decisão de 2026-12-06); `base_url` contorna |
| TODO: confirmar no sandbox o `total` de `customers.search` com mais de uma página (P-23) | se o `q` também não filtrar o `total`, `search` entrega um número plausível e errado como quantidade de achados | leitura no sandbox pelo mantenedor; resultado em `PENDENCIAS-PAGBANK.md` |
| TODO: confirmar no sandbox o padrão de `interval` de `POST /plans` (P-24) | se não for `MONTH` e 1, `plans.create_or_find` com `interval` omitido levanta `AmbiguousPlan` em vez de devolver o plano já criado (sem duplicar) | escrita no sandbox autorizada pelo mantenedor; resultado em `PENDENCIAS-PAGBANK.md` |
| TODO: confirmar em produção os campos da assinatura (P-20) | leitores podem vir `nil`; a listagem pode levantar | depois da 1.0, pelo mantenedor (decisão de 2026-12-06) |
| `.github/required-checks.yml` não é comparado ao ruleset real | ruleset mudado só pela interface diverge do espelho sem falhar spec | conferência manual com `gh api` ([`CONFIGURACAO-GITHUB.md`](CONFIGURACAO-GITHUB.md)); um job agendado com token de leitura de administração resolveria |
