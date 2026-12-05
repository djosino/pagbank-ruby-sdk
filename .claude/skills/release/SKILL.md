---
name: release
description: Confere o que está em Unreleased e dispara o workflow manual Release (versão, tag, GitHub Release, RubyGems). Use quando o usuário pedir para liberar uma versão.
---

# release

Argumento: `patch`, `minor` ou `major` (ou a versão `X.Y.Z`, que precisa ser uma dessas três
a partir do `REVISION`). Versão, tag e release são feitos **só** pelo workflow `release.yml`;
nunca edite `REVISION` nem crie tag à mão.

## Passos

A primeira publicação (0.1.0) sai de `REVISION` `0.0.0` com `minor`.

1. Atualize a `main` (`git switch main && git pull --ff-only`) e mostre `REVISION` e o
   conteúdo de `## [Unreleased]`. Sem conteúdo, não há o que lançar.
2. Antes da 1.0.0, mudança incompatível sobe a menor e precisa estar marcada **BREAKING**.
3. `just ci` verde, todos os itens de `docs/ESPECIFICACAO.md` §13 cumpridos e nenhuma linha
   "bloqueia a 0.1.0" em `docs/PENDENCIAS-PAGBANK.md`. Se faltar algo, pare.
4. Diga a versão que vai sair e peça confirmação: o workflow commita na `main` e a
   publicação no RubyGems não tem volta.
5. `gh workflow run release.yml --ref main -f bump=<patch|minor|major>`.
6. Acompanhe (`gh run watch`) e confira a tag `vX.Y.Z`, o Release com o `.gem` e o job
   `RubyGems`. Se um job falhar depois do push, use `gh run rerun <id> --failed`.
