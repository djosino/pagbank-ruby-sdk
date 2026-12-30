# AGENTS.md

SDK Ruby não oficial para a API de Pagamentos Recorrentes (Assinaturas) e o Connect do
PagBank. Sem dependências de runtime além da stdlib. O comportamento vem **somente** da
documentação oficial e do que foi observado (veja `docs/REFERENCIAS.md`).

Este arquivo é a fonte única das instruções para agentes de IA, tanto para escrever quanto
para revisar (a seção `Code Review Rules`, no fim). O `CLAUDE.md` só o importa.

## Antes de escrever código

1. Leia `docs/ESPECIFICACAO.md` (interface e comportamento) e `docs/WORKFLOWS.md` (a ordem).
2. Leia as rules da área, `docs/PENDENCIAS-PAGBANK.md` e `docs/DEBITOS.md`. Rules são
   vinculantes: se uma conflitar com o pedido, pare e pergunte.

## Comandos

| Comando | O que faz |
|---|---|
| `bin/setup` | `bundle install` e ativa os hooks de `.githooks` |
| `just` / `just test` | `bundle exec rspec` |
| `just format-check` | `bundle exec rubocop` |
| `just format` | `bundle exec rubocop -A` |
| `just audit` | `bundler-audit check --update` |
| `just build` | empacota a gem e remove o `.gem` |
| `just ci` | lint, testes, auditoria e build; o CI ainda roda gitleaks e instala o pacote isolado |

Rode `just ci` antes de abrir PR. Ruby >= 3.3.

## Mapa do código

| Caminho | Papel |
|---|---|
| `lib/pagbank_sdk.rb` | ponto de entrada |
| `lib/pagbank_sdk/version.rb` | `PagBankSDK::VERSION`, lida de `REVISION` |
| `lib/pagbank_sdk/client.rb` | `PagBankSDK::Client`: entrada pública |
| `lib/pagbank_sdk/configuration.rb` | validação de token, ambiente e URL |
| `lib/pagbank_sdk/transport.rb` | caminho único de toda requisição |
| `lib/pagbank_sdk/http.rb` | `net/http`: TLS, timeouts, sem retry |
| `lib/pagbank_sdk/response_parser.rb` | status e corpo em valor ou erro |
| `lib/pagbank_sdk/errors.rb` | hierarquia de erros, inclusive `AmbiguousMatch` e as subclasses `AmbiguousSubscription` e `AmbiguousPlan` |
| `lib/pagbank_sdk/filter.rb` | máscara de cartão e dado pessoal |
| `lib/pagbank_sdk/instrumentation.rb` | chamada segura do `on_request` |
| `lib/pagbank_sdk/idempotency_key.rb` | chave determinística e escolha entre partes e chave pronta |
| `lib/pagbank_sdk/connect.rb` | `PagBankSDK::Connect`: challenge, decifração e chave pública |
| `lib/pagbank_sdk/pagination.rb` | listagem completa ou `IncompleteListing` |
| `lib/pagbank_sdk/search_result.rb` | `SearchResult`: uma página de busca |
| `lib/pagbank_sdk/subscription_result.rb` | `SubscriptionResult`: assinatura e `created?` de `create_or_find` |
| `lib/pagbank_sdk/plan_result.rb` | `PlanResult`: plano e `created?` de `plans.create_or_find` |
| `lib/pagbank_sdk/card.rb` | normalização do CVV |
| `lib/pagbank_sdk/status.rb` | constantes de status |
| `lib/pagbank_sdk/resources/base.rb` | base dos recursos: payload, CVV, chave de idempotência, listagem e `reference_id` de `create_or_find` |
| `lib/pagbank_sdk/resources/plans.rb` | `plans.create` e `create_or_find` |
| `lib/pagbank_sdk/resources/customers.rb` | `customers.create`, `update_billing_info`, `each`, `all` e `search` |
| `lib/pagbank_sdk/resources/public_keys.rb` | `public_keys.fetch` e `create` |
| `lib/pagbank_sdk/resources/subscriptions.rb` | `subscriptions.create`, `create_or_find`, `find`, `each`, `all`, `cancel` e `invoices` |
| `lib/pagbank_sdk/resources/invoices.rb` | `invoices.payments` |
| `lib/pagbank_sdk/resources/payments.rb` | `payments.refund` |
| `lib/pagbank_sdk/record.rb` | base dos objetos de leitura |
| `lib/pagbank_sdk/records/plan.rb` | `Plan` |
| `lib/pagbank_sdk/records/customer.rb` | `Customer` |
| `lib/pagbank_sdk/records/subscription.rb` | `Subscription` |
| `lib/pagbank_sdk/records/invoice.rb` | `Invoice` |
| `lib/pagbank_sdk/records/payment.rb` | `Payment` |
| `lib/pagbank_sdk/records/refund.rb` | `Refund` |
| `lib/pagbank_sdk/webhook.rb` | `Webhook.parse` e a entrada pública do webhook |
| `lib/pagbank_sdk/webhook/event.rb` | `Webhook::Event` |
| `lib/pagbank_sdk/webhook/events.rb` | nomes dos eventos |
| `lib/pagbank_sdk/webhook/signature.rb` | verificação do `x-payload-signature` |
| `lib/pagbank_sdk/webhook/public_key.rb` | busca da chave pública do webhook |
| `spec/support/client_helpers.rb` | cliente de teste que coleta o `on_request` |
| `spec/spec_helper.rb` | WebMock sem rede e SimpleCov |
| `spec/support/synthetic_data.rb` | CPFs fictícios permitidos nas fixtures |
| `spec/support/repo_root.rb` | caminhos da raiz usados pelas specs de convenção |
| `spec/conventions/` | specs que impõem as regras do repositório |
| `bin/changelog-notes` | extrai do changelog as notas de uma versão |
| `bin/prepare-release` | sobe `REVISION` e fecha `[Unreleased]`; usado pelo `release.yml` |
| `script/homologacao/connect_public_key.rb` | serve, grava e confere o endpoint da chave pública do Connect ([`docs/HOMOLOGACAO.md`](docs/HOMOLOGACAO.md)) |
| `script/homologacao/connect_challenge.rb` | mede o Connect challenge na API real, sem imprimir credencial |
| `.github/required-checks.yml` | espelho dos checks obrigatórios do ruleset `main` |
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
| [`docs/rules/learning.md`](docs/rules/learning.md) | não repetir erros: rule, spec e índice |
| [`docs/rules/docs-sync.md`](docs/rules/docs-sync.md) | o que atualizar a cada mudança |
| [`docs/rules/code-comments.md`](docs/rules/code-comments.md) | comentário com o porquê vigente e débito inline |

## Ao final de cada implementação (obrigatório)

Toda feature, fix, change OpenSpec ou workflow termina com:

1. **Perguntar:** "o que, nesta implementação, alguém (humano ou agente) erraria de novo se
   não estivesse escrito?". Vale padrão novo, armadilha, bug cuja causa pode voltar,
   divergência da fonte (documentação oficial ou o observado) ou decisão de convenção.
2. **Criar ou atualizar** a rule em `docs/rules/`. Área que já tem arquivo é atualizada, não
   duplicada. Rule que ficou errada é corrigida ou removida.
3. **Transformar em spec** o que for verificável (de preferência em `spec/conventions/`).
4. **Registrar no índice** abaixo quando o arquivo for novo.
5. **Sincronizar a documentação** conforme [`docs/rules/docs-sync.md`](docs/rules/docs-sync.md).
6. **Registrar o débito** criado ou pago em [`docs/DEBITOS.md`](docs/DEBITOS.md).
7. Sem rule nova, dizer no PR: "sem rule nova: motivo". Não pular em silêncio.

O mesmo vale fora do fim da tarefa: correção do dono, achado de revisão, bug ou CI quebrado
viram rule (e spec) no mesmo PR da correção. Detalhes em
[`docs/rules/learning.md`](docs/rules/learning.md).

## Formato de uma rule

```markdown
### <Regra no imperativo, uma linha>

**Por quê**: o incidente, bug ou decisão que a originou.

**Como aplicar**: onde vale e o padrão concreto.

**Como verificar**: spec, grep ou checagem que denuncia a violação.
```

## Limites do agente

Nunca: push na `main`, `--no-verify`, ler `.env` ou chaves, colar credenciais, ids reais ou
dados pessoais, publicar no RubyGems sem pedido do dono, chamar a API de produção, inventar
campo ou comportamento sem fonte.

## Code Review Rules

Escreva a revisão em pt-BR, citando arquivo, linha e o cenário concreto de falha. A gem é
pública e movimenta dinheiro. Estilo e formatação ficam com o RuboCop.

**P0**: cobrança, estorno, assinatura ou plano em dobro; credencial, chave, cartão, CVV ou
dado pessoal exposto (log, exceção, `inspect`, fixture, documento); assinatura de webhook
ou TLS que aceita o que devia recusar; merge ou push passando a publicar a gem.

**P1**: resultado parcial ou errado entregue como certo; quebra do contrato público;
comportamento da API sem fonte.

### O CI pode não ter rodado

Em PR de branch fora de `feat/`, `infra/` ou `test/`, lint, testes, segurança e pacote são
pulados e o check `CI` fica verde. Nesses, o verde não prova nada: aponte também o que os
testes ou as specs de `spec/conventions/` recusariam.

### Dinheiro (P0)

- A derivação da chave de idempotência não muda; vetor literal alterado em spec é o sinal.
- Nada repete requisição sozinho (`max_retries = 0`): há `PUT` que cancela e troca cartão.
- O PagBank não deduplica pela chave e o `reference_id` não é único. `create_or_find` só
  cria com zero achadas na listagem **completa**, compara `reference_id` por igualdade exata
  (o filtro casa por trecho), confere `customer.id` (assinatura) ou valor e intervalo
  (plano) e conta objeto inativo ou cancelado como existente. Na dúvida, `Ambiguous*` sem
  `POST`. Texto que prometa que a chave ou o método evitam toda duplicidade está errado.
- Listagem devolve tudo ou levanta `IncompleteListing`; `offset` é número de página; uma
  página de busca nunca prova que algo não existe.
- Cancelar, estornar e trocar cartão: qualquer 2xx é sucesso. Exigir corpo faria o
  consumidor registrar o contrário do PagBank.

### Dados sensíveis (P0)

- Campo sensível novo entra na máscara do `filter.rb`, com spec. Máscara não se afrouxa:
  CVV e termo de busca são apagados com qualquer tamanho.
- Exceção convertida usa `cause: nil` e mensagem sem o valor, o payload ou a URL; o
  `logger` recebe só a classe do erro; a resposta de `/oauth2/token` não vai ao gancho.
- Objeto com credencial ou dado pessoal não os mostra em `inspect`, `to_s` e
  `pretty_print`.
- Escrita que leva cartão confere `security_code` (String, nunca convertida) pelo `check:`
  do `Transport`, em todo caminho do payload com `card`.
- Assinatura de webhook: só chave pública EC, sobre o corpo cru, `false` para entrada
  inválida. Conexão sempre `https` com `VERIFY_PEER`.
- Repositório público: nenhum id real do PagBank, dado pessoal, URL de notificação, caminho
  local ou nome de quem usa a gem.

### Fonte e contrato (P1)

- Campo, endpoint, host ou status novo cita a página oficial ou um fato registrado em
  `docs/PENDENCIAS-PAGBANK.md`; suposição leva `[ASSUMPTION <url>]` e linha nesse arquivo.
  O observado vale mais que a página e não se estende de um endpoint a outro.
- Falha de resultado desconhecido (`NetworkError`, `ServerError`, `InvalidResponse`) não
  vira recusa definitiva, nem o contrário.
- Mudança de método público, retorno ou classe de erro traz `CHANGELOG.md` em
  `[Unreleased]` (antes da 1.0.0, incompatível leva **BREAKING**), README e
  `docs/ESPECIFICACAO.md`.
- `REVISION` não se edita à mão: versão e publicação só pelo `release.yml`, manual.
