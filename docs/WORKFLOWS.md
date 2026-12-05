# Workflows de implementação

Um workflow por sessão de agente e por PR, na ordem. Cada um lê `AGENTS.md` e a seção
citada de [`ESPECIFICACAO.md`](ESPECIFICACAO.md), termina com `just ci` verde, entrada no
`CHANGELOG.md`, mapa do `AGENTS.md` atualizado e a pergunta sobre rule nova.

| W | Branch | Entrega | Seções | Depende |
|---|---|---|---|---|
| 1 | `feat/transport` | configuração, cliente, HTTP, erros, filtro, gancho | 3, 4, 8, 9 | — |
| 2 | `feat/utilities` | `IdempotencyKey`, `Card`, `Status`, registros | 6, 8, 12 | 1 |
| 3 | `feat/customers-plans` | planos, assinantes, chave pública | 5 | 2 |
| 4 | `feat/pagination` | paginação, listagem e busca de assinantes | 7 | 3 |
| 5 | `feat/subscriptions` | assinaturas, faturas, pagamentos, estorno | 5 | 4 |
| 6 | `feat/webhook` | parser, eventos, assinatura, busca da chave | 10 | 1 |
| 7 | `feat/connect` | challenge, decifração, chave derivada | 11 | 1 |
| 8 | `docs/readme-0-1-0` | README completo, revisão de segurança, sandbox das pendências | 13 | 1–7 |

W6 e W7 podem correr em paralelo com W3–W5 (usar `git worktree`).

## Revisão de cada workflow

Antes do merge, uma sessão **nova** revisa o PR contra a especificação, as rules e as
fontes, procurando: cobrança em dobro, lista parcial, dado sensível em log ou erro,
comportamento sem fonte.

## Depois da 0.1.0

Adoção no app consumidor: issues #171 a #180 (a #181 é a própria gem). A ordem mudou: a gem
vem primeiro. As issues ainda pedem um cliente dentro do app e a #181 ainda depende da #180;
o dono precisa ajustá-las antes da adoção.

## Workflows do GitHub Actions

| Arquivo | Quando | Faz |
|---|---|---|
| `.github/workflows/ci.yml` | PR, push na `main`, chamado pelo release | lint, testes, segurança, pacote |
| `.github/workflows/release.yml` | manual | versão, tag, GitHub Release, RubyGems |

## Prompt padrão

```text
Implemente o workflow W<n> de docs/WORKFLOWS.md. Leia AGENTS.md, as rules e a seção citada
de docs/ESPECIFICACAO.md. Use os services PagBank do app consumidor só
como referência de comportamento observado. Branch, PR, `just ci` verde, sem push na main.
```
