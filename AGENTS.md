# AGENTS.md

SDK Ruby não oficial para a API de Pagamentos Recorrentes (Assinaturas) e o Connect do
PagBank. Sem dependências de runtime além da stdlib. O comportamento vem **somente** da
documentação oficial e do que foi observado (veja `docs/REFERENCIAS.md`).

Este arquivo é a fonte única das instruções para agentes de IA. O `CLAUDE.md` só o importa.

## Antes de escrever código

1. Leia `docs/ESPECIFICACAO.md` (interface e comportamento) e `docs/WORKFLOWS.md` (a ordem).
2. Leia as rules abaixo e `docs/PENDENCIAS-PAGBANK.md`.

## Comandos

| Comando | O que faz |
|---|---|
| `bin/setup` | `bundle install` e ativa os hooks de `.githooks` |
| `just` / `just test` | `bundle exec rspec` |
| `just format-check` | `bundle exec rubocop` |
| `just format` | `bundle exec rubocop -A` |
| `just audit` | `bundler-audit check --update` |
| `just build` | empacota a gem e remove o `.gem` |
| `just ci` | lint + testes + auditoria, a mesma sequência do CI |

Rode `just ci` antes de abrir PR. Ruby >= 3.3.

## Mapa do código

| Caminho | Papel |
|---|---|
| `lib/pagbank_sdk.rb` | ponto de entrada |
| `lib/pagbank_sdk/version.rb` | `PagBankSDK::VERSION`, lida de `REVISION` |
| `spec/spec_helper.rb` | WebMock sem rede e SimpleCov |
| `spec/support/synthetic_data.rb` | CPFs fictícios permitidos nas fixtures |
| `spec/support/repo_root.rb` | caminhos da raiz usados pelas specs de convenção |
| `spec/conventions/` | specs que impõem as regras do repositório |
| `bin/changelog-notes` | extrai do changelog as notas de uma versão |
| `bin/prepare-release` | sobe `REVISION` e fecha `[Unreleased]`; usado pelo `release.yml` |
| `.github/workflows/ci.yml` | lint, testes (3.3, 3.4, estável), segurança e pacote |
| `.github/workflows/release.yml` | release manual: versão, commit, tag, GitHub Release e RubyGems |
| `.githooks/` | `pre-push` (recusa `main`) e `commit-msg` (Conventional Commits) |

Cada arquivo novo em `lib/` acrescenta sua linha neste mapa.

## Skills do projeto

- `/gen-endpoint`: cria um endpoint, fixture e spec a partir de uma página da documentação.
- `/sync-spec`: compara a documentação com o SDK e lista lacunas e divergências.
- `/release`: confere o que está pronto e dispara o workflow manual `Release`.

## Rules

| Arquivo | Assunto |
|---|---|
| [`docs/rules/ruby-style.md`](docs/rules/ruby-style.md) | estilo e idioma do código |
| [`docs/rules/testing.md`](docs/rules/testing.md) | specs sem rede, dados sintéticos, cobertura |
| [`docs/rules/security.md`](docs/rules/security.md) | segredos, cartão e dados pessoais |
| [`docs/rules/api-fidelity.md`](docs/rules/api-fidelity.md) | fontes, `[ASSUMPTION]` e fatos observados |
| [`docs/rules/money-safety.md`](docs/rules/money-safety.md) | idempotência, retry e listagem completa |
| [`docs/rules/git.md`](docs/rules/git.md) | PR, branches e commits |
| [`docs/rules/release.md`](docs/rules/release.md) | versão, changelog, tag |
| [`docs/rules/ai-usage.md`](docs/rules/ai-usage.md) | uso seguro de agentes de IA |

Toda implementação termina com a pergunta "há rule nova ou desatualizada?". Sem rule,
escreva "sem rule nova: motivo" na descrição do PR.

## Limites do agente

Nunca: push na `main`, `--no-verify`, ler `.env` ou chaves, colar credenciais, ids reais ou
dados pessoais, publicar no RubyGems sem pedido do dono, chamar a API de produção, inventar
campo ou comportamento sem fonte.
