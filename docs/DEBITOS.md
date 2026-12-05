# Débitos conhecidos

O que falta e o efeito hoje. Pago o débito, a linha sai no mesmo PR.

| Débito | Efeito | Onde resolve |
|---|---|---|
| Rules de paginação e 2xx por endpoint citam specs que ainda não existem | nada impede a violação até o código chegar | W3 a W5 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| Premissas da API não testadas no sandbox | a especificação pode estar errada | [`PENDENCIAS-PAGBANK.md`](PENDENCIAS-PAGBANK.md). Paginação confirmada só no sandbox; teto de `limit` desconhecido |
| Workflow de release nunca rodou | `release.yml` sem prova real | primeiro release ([`CONFIGURACAO-GITHUB.md`](CONFIGURACAO-GITHUB.md)) |
| TODO: confirmar `resource.current_invoice.payments` em payload real (P-16) | `initial_payment_approved?` pode devolver sempre `false` | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar a assinatura do webhook em notificação real (P-10) | header, curva e host de produção da chave não observados | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: `fetch_public_key` não confere se `public_key` é String | resposta fora do formato volta como veio e toda assinatura é recusada sem erro | `lib/pagbank_sdk/webhook/public_key.rb` |
| TODO: `valid_signature?` aceita chave EC privada como `public_key` | erro de configuração passa despercebido | `lib/pagbank_sdk/webhook/signature.rb` |
| TODO: README não orienta guardar a chave nem tratar assinatura inválida | quem copia o exemplo busca a chave a cada notificação | W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| TODO: validar o Connect challenge no sandbox (P-11) | Bearer em `/oauth2/token`, campos da resposta, uso na chamada seguinte, validade e host de produção não observados | antes da 0.1.0, W8 de [`WORKFLOWS.md`](WORKFLOWS.md) |
