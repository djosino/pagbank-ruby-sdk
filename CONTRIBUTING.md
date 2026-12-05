# Como contribuir

## Preparar o ambiente

```bash
bin/setup   # bundle install e ativa os hooks de .githooks
just        # roda os testes
```

Requer Ruby 3.3 ou mais novo. O código e as descrições de spec ficam em inglês; README e
`docs/` ficam em português do Brasil.

## Fluxo

1. Crie uma branch a partir da `main`. Push direto na `main` é bloqueado.
2. Escreva os testes junto do código. Valores esperados vêm literalmente das fontes de
   [`docs/REFERENCIAS.md`](docs/REFERENCIAS.md), nunca da própria implementação.
3. Rode `just ci` (lint, testes, auditoria e build; o CI ainda roda gitleaks e instala o pacote isolado).
4. Atualize `## [Unreleased]` em [`CHANGELOG.md`](CHANGELOG.md) se a mudança for visível ao
   consumidor.
5. Abra o PR preenchendo o checklist do template e cite a fonte de cada
   comportamento novo.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/pt-br/): `tipo(escopo)!: descrição`,
com tipo e escopo em inglês e descrição em pt-BR minúscula. Exemplo:
`feat(client): adiciona o transporte http`.

## Comportamento sem confirmação

Siga [`docs/rules/api-fidelity.md`](docs/rules/api-fidelity.md): marque `[ASSUMPTION]` no
código e registre em `docs/PENDENCIAS-PAGBANK.md`.

## Releases

Só pelo workflow manual: *Actions > Release > Run workflow*, na `main`, escolhendo `patch`,
`minor` ou `major`. Merge de PR não publica nada. Veja
[`docs/rules/release.md`](docs/rules/release.md).

## Regras do projeto e uso de IA

O índice está em [`AGENTS.md`](AGENTS.md). Todo PR com código gerado por IA passa por
revisão humana e pelos mesmos gates do CI.
