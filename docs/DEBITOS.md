# Débitos conhecidos

O que falta e o efeito hoje. Pago o débito, a linha sai no mesmo PR.

| Débito | Efeito | Onde resolve |
|---|---|---|
| Rules de idempotência, paginação e 2xx por endpoint citam specs que ainda não existem | nada impede a violação até o código chegar | W2 a W5 de [`WORKFLOWS.md`](WORKFLOWS.md) |
| Premissas da API não testadas no sandbox | a especificação pode estar errada | [`PENDENCIAS-PAGBANK.md`](PENDENCIAS-PAGBANK.md). Paginação confirmada só no sandbox; teto de `limit` desconhecido |
| Workflow de release nunca rodou | `release.yml` sem prova real | primeiro release ([`CONFIGURACAO-GITHUB.md`](CONFIGURACAO-GITHUB.md)) |
