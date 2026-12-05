---
name: gen-endpoint
description: Cria um endpoint do SDK (código, fixture, spec e entrada no mapa do AGENTS.md) a partir de uma página da documentação do PagBank e de docs/ESPECIFICACAO.md. Use ao implementar um endpoint novo.
---

# gen-endpoint

Argumento: o endpoint (ex.: `GET /subscriptions`) ou a URL da referência.

## Passos

1. Leia a linha do endpoint em `docs/ESPECIFICACAO.md` e a URL em `docs/REFERENCIAS.md`.
2. Abra a página da referência e liste, sem completar de memória: método, caminho, headers,
   query params, corpo, chaves da resposta, status e erros.
3. Doc, especificação e observado divergem: vale o observado; marque `[ASSUMPTION <url>]`
   no código e registre em `docs/PENDENCIAS-PAGBANK.md`.
4. Escreva a spec primeiro, com valores literais da fonte e requisições stubadas.
5. Crie a fixture sintética em `spec/fixtures/`. CPFs só de `spec/support/synthetic_data.rb`.
6. Implemente em `lib/pagbank_sdk/`, em inglês, só com a stdlib.
7. Acrescente o arquivo ao "Mapa do código" do `AGENTS.md` e a entrada em `## [Unreleased]`.
8. Rode `just ci`. Feche perguntando se há rule nova ou desatualizada em `docs/rules/`.

## Não faça

Não invente campo, valor ou comportamento sem fonte. Não use dado real.
