# Política de segurança

## Reportar uma vulnerabilidade

Não abra issue pública. Use o recurso **Report a vulnerability** da aba *Security* do
repositório no GitHub (relato privado) ou escreva para o mantenedor listado em
[`.github/CODEOWNERS`](.github/CODEOWNERS).

Inclua a versão da gem, o que foi observado e como reproduzir, sem credenciais nem dados
pessoais reais. A resposta inicial deve sair em até 5 dias úteis.

## Versões suportadas

Apenas a versão mais recente recebe correções de segurança (a gem está antes da 1.0.0).

## Regras para quem contribui

- Nunca commitar credenciais, tokens, `client_secret` ou arquivos `.env`.
- Nunca usar dados pessoais reais (CPF, nome, endereço, telefone, e-mail) em código,
  fixtures, logs ou documentação. As fixtures usam só os CPFs fictícios de
  `spec/support/synthetic_data.rb`.
- O CI roda `bundler-audit` e uma varredura de segredos em todo PR.
- Se um segredo for commitado, trate-o como vazado: revogue-o primeiro e só então limpe
  o histórico.
