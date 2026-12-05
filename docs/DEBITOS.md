# Débitos conhecidos

O que falta e o efeito hoje. Pago o débito, a linha sai no mesmo PR.

| Débito | Efeito | Onde resolve |
|---|---|---|
| Premissas da API não testadas no sandbox | a especificação pode estar errada | [`PENDENCIAS-PAGBANK.md`](PENDENCIAS-PAGBANK.md). Paginação confirmada só no sandbox; teto de `limit` desconhecido |
| Releitura das páginas não elimina a corrida da paginação por `offset` | registro alterado durante a varredura ainda pode ficar de fora | a API não documenta cursor nem ordenação |
| Workflow de release nunca rodou | `release.yml` sem prova real | primeiro release ([`CONFIGURACAO-GITHUB.md`](CONFIGURACAO-GITHUB.md)) |
| TODO: confirmar `resource.current_invoice.payments` em payload real (P-16) | `initial_payment_approved?` pode devolver sempre `false` | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar a assinatura do webhook em notificação real (P-10) | header, curva e host de produção da chave não observados | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: `fetch_public_key` não confere se `public_key` é String | resposta fora do formato volta como veio e toda assinatura é recusada sem erro | `lib/pagbank_sdk/webhook/public_key.rb` |
| TODO: `valid_signature?` aceita chave EC privada como `public_key` | erro de configuração passa despercebido | `lib/pagbank_sdk/webhook/signature.rb` |
| TODO: README não orienta guardar a chave nem tratar assinatura inválida | quem copia o exemplo busca a chave a cada notificação | W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar o Connect challenge no sandbox (P-11) | Bearer em `/oauth2/token`, campos da resposta, uso na chamada seguinte, validade e host de produção não observados | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: confirmar o corpo de `POST /plans` (P-17) | se vier sem `id`, plano criado vira `InvalidResponse` | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar `security_code` como String (P-2) | assinante e troca de cartão podem ser recusados | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar o corpo da troca de cartão como array (P-7) | `update_billing_info` pode ser recusado | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar `public_keys.create` (P-8, P-15) | rotação desconhecida; o `PUT` sem corpo pode ser recusado | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar a busca de assinantes (P-6, P-18) | `reference_id` pode ser ignorado e devolver outros assinantes; termo com acento no header pode não ser encontrado | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar `security_code` junto de `encrypted` (P-19) | assinante e troca de cartão podem ser recusados | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar o cancelamento sem corpo (P-15) | `subscriptions.cancel` pode ser recusado | bloqueia o release; W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: confirmar em produção os campos das faturas (P-5) | `invoices` pode levantar sempre; `amount_cents` pode vir `nil` | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: confirmar em produção os campos da assinatura (P-20) | leitores podem vir `nil`; a listagem pode levantar | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar o estorno com `amount` (P-12) | o estorno pode ser recusado | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar `security_code` como String na criação de assinatura (P-2) | a assinatura pode ser recusada | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
