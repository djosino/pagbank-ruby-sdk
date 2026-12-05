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
- [ ] Proteção da `main` (PR obrigatório, checks `Lint`, `Test (Ruby 3.3)`,
  `Test (Ruby 3.4)`, `Test (Ruby ruby)`, `Security`, `Package`); repositório
  privado no plano Free pode não oferecer.
- [ ] Dependabot alerts e updates; secret scanning e push protection.
- [ ] Private vulnerability reporting.
- [ ] `GITHUB_TOKEN` com permissão padrão somente leitura.
- [ ] Antes do primeiro release: tornar o repositório público (o código vai para o RubyGems).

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
