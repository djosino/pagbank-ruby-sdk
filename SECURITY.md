# Política de segurança

## Reportar uma vulnerabilidade

Não abra issue nem pull request público. Use **Report a vulnerability**, na aba *Security*
do repositório no GitHub (relato privado).

Inclua a versão da gem (ou o commit), o que foi observado e como reproduzir, sem
credenciais nem dados pessoais reais. A resposta inicial deve sair em até 5 dias úteis.

## Versões suportadas

Apenas a versão mais recente recebe correções de segurança (a gem está antes da 1.0.0).

## Dados sensíveis que a gem trata

- Credenciais: token da conta, `client_id`, `client_secret`, chave privada do Connect,
  access token e challenge.
- Cartão: cartão cifrado, CVV, token e dígitos do cartão.
- Dados pessoais de assinantes: CPF ou CNPJ, nome, e-mail, telefone, endereço e data de
  nascimento, inclusive nas notificações de webhook.

O que a gem mascara e o que fica por conta de quem a usa está no
[README](README.md#dados-sensíveis).

## Regras para quem contribui

As práticas obrigatórias estão em [`docs/rules/security.md`](docs/rules/security.md). O
essencial:

- Nunca commitar credenciais, tokens, `client_secret` ou arquivos `.env`.
- Nunca usar dados pessoais reais (CPF, nome, endereço, telefone, e-mail) em código,
  fixtures, logs ou documentação. As fixtures usam só os CPFs fictícios de
  `spec/support/synthetic_data.rb`.
- Rodar `just ci` antes do PR. O job de segurança do CI (`bundler-audit` e varredura de
  segredos) segue os gatilhos de [`ci.yml`](.github/workflows/ci.yml).
- Se um segredo for commitado, trate-o como vazado: revogue-o primeiro e só então limpe
  o histórico.
