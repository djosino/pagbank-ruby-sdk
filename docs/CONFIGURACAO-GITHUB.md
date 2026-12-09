# Configuração do GitHub

Passos do dono do repositório; o código não consegue aplicá-los.

## Criar o repositório

O repositório remoto ainda não existe. O hook `pre-push` recusa qualquer push na `main`,
inclusive o primeiro; **só o dono**, uma única vez, desliga o hook neste comando:

```sh
gh repo create djosino/pagbank-ruby-sdk --private --source . --remote origin
git -c core.hooksPath=/dev/null push -u origin main
bin/setup
```

## Checklist

- [ ] MFA na conta dona.
- [x] Proteção da `main`: ruleset `main` com PR obrigatório, sem bypass, e os checks de
  [`.github/required-checks.yml`](../.github/required-checks.yml), `strict` e fixados no
  GitHub Actions (veja abaixo).
- [ ] Dependabot alerts e updates; secret scanning e push protection.
- [ ] Private vulnerability reporting.
- [ ] `GITHUB_TOKEN` com permissão padrão somente leitura.
- [ ] Antes do primeiro release: tornar o repositório público (o código vai para o RubyGems).

## Checks obrigatórios da `main`

`.github/required-checks.yml` espelha o ruleset; a spec
`spec/conventions/required_checks_spec.rb` só garante que ele bate com o `ci.yml`. Conferir o
ruleset real contra o espelho:

```sh
gh api repos/djosino/pagbank-ruby-sdk/rulesets/28833831 \
  -q '.rules[] | select(.type == "required_status_checks") | .parameters'
```

Para aplicar o espelho (substitui só a regra de checks e mantém as outras):

```sh
ruby -ryaml -rjson -e '
  m = YAML.load_file(".github/required-checks.yml")
  rs = JSON.parse(`gh api repos/djosino/pagbank-ruby-sdk/rulesets/#{m["ruleset_id"]}`)
  rule = rs["rules"].find { |r| r["type"] == "required_status_checks" }
  rule["parameters"]["strict_required_status_checks_policy"] = m["strict"]
  rule["parameters"]["required_status_checks"] =
    m["checks"].map { |c| { "context" => c, "integration_id" => m["integration_id"] } }
  puts JSON.generate("rules" => rs["rules"])
' | gh api -X PUT repos/djosino/pagbank-ruby-sdk/rulesets/28833831 --input -
```

Faça isso logo antes do merge do PR que muda um job: antes, o PR ainda não publica o nome
novo e fica bloqueado; depois, os outros PRs esperam um check que não existe mais.

## RubyGems

| Item | Onde | Valor |
|---|---|---|
| `PUBLISH_TO_RUBYGEMS` | variável de Actions | `true` |
| `RUBYGEMS_API_KEY` | segredo de Actions | chave com MFA |

Com MFA obrigatório, o dono pode precisar publicar à mão.

## Primeira versão

`REVISION` está em `0.0.0` (nada publicado). Dispare o `release.yml` com `bump=minor` para
sair a `0.1.0`. Não edite `REVISION` à mão.

Se a `main` for protegida, libere o GitHub Actions para o push do job `Commit and tag`.
