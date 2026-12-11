# Referências

Consultadas em 2026-12-05; `ambientes-disponiveis` e `criptografia-e-chave-publica`
relidas em 2026-12-06 (P-1). `criar-plano`, `listar-planos`, `inativar-plano` e
`alterar-plano` lidas em 2026-12-06 (issue #61). `codigos-de-erros-assinaturas`,
`criar-assinatura` e `inativar-plano` relidas em 2026-12-06 (issue #66).
`validacao-de-autenticidade`, `consultar-chave-publica`, `webhooks-assinaturas` e as páginas
de chave pública de Assinaturas lidas em 2026-12-06 (issue #54). `connect-challenge`,
`obter-access-token` e `ambientes-disponiveis` relidas, e `connect`, `criar-aplicacao`,
`certificado-digital`, `criar-certificado-digital`, `codigos-de-erro-connect` e
`codigos-de-erro-certificado-digital` lidas em 2026-12-07 (issue #55). Todas as páginas da
tabela abaixo e os guias `connect-challenge`, `ambientes-disponiveis`,
`criptografia-e-chave-publica` e `pagamentos-recorrentes` relidas em 2026-12-07 (`/sync-spec`):
nenhuma atualizada depois de 2026-11-05. `webhooks-assinaturas`, `validacao-de-autenticidade` e
`criar-plano` relidas, e `preferencias-de-notificacao`, `consultar-preferencias-notificacoes`
e `alterar-preferencias-notificacoes` lidas em 2026-12-08 (issue #58). `connect-challenge`
relida em 2026-12-09 (formato do endpoint da chave pública e formulário de cadastro do
sandbox; issue #55). Índice completo:
<https://developer.pagbank.com.br/llms.txt>.

## Guias

- [Pagamentos Recorrentes](https://developer.pagbank.com.br/docs/pagamentos-recorrentes)
- [Assinaturas](https://developer.pagbank.com.br/docs/assinaturas) · [Planos](https://developer.pagbank.com.br/docs/planos) · [Assinantes](https://developer.pagbank.com.br/docs/assinantes)
- [Chaves públicas e de idempotência](https://developer.pagbank.com.br/docs/chaves-publicas-e-de-idempotencia)
- [Connect](https://developer.pagbank.com.br/docs/connect) · [Connect challenge](https://developer.pagbank.com.br/docs/connect-challenge) · [Certificado digital](https://developer.pagbank.com.br/docs/certificado-digital)
- [Ambientes disponíveis](https://developer.pagbank.com.br/docs/ambientes-disponiveis)
- [Preferências de notificação](https://developer.pagbank.com.br/devpagbank/docs/preferencias-de-notificacao)
- [Criptografia e chave pública](https://developer.pagbank.com.br/docs/criptografia-e-chave-publica)

## Referência da API

| Assunto | Página |
|---|---|
| Access token (Connect) | [obter-access-token](https://developer.pagbank.com.br/reference/obter-access-token) |
| Criar aplicação (Connect) | [criar-aplicacao](https://developer.pagbank.com.br/reference/criar-aplicacao) |
| Códigos de erro (Connect) | [codigos-de-erro-connect](https://developer.pagbank.com.br/reference/codigos-de-erro-connect) |
| Criar certificado digital | [criar-certificado-digital](https://developer.pagbank.com.br/reference/criar-certificado-digital) |
| Códigos de erro (certificado digital) | [codigos-de-erro-certificado-digital](https://developer.pagbank.com.br/reference/codigos-de-erro-certificado-digital) |
| Criar chave pública | [criar-chave-publica-pagamento-recorrente](https://developer.pagbank.com.br/reference/criar-chave-publica-pagamento-recorrente) |
| Consultar chave pública | [consultar-chave-publica-pagamento-recorrente](https://developer.pagbank.com.br/reference/consultar-chave-publica-pagamento-recorrente) |
| Criar plano | [criar-plano](https://developer.pagbank.com.br/reference/criar-plano) |
| Listar planos | [listar-planos](https://developer.pagbank.com.br/reference/listar-planos) |
| Alterar plano | [alterar-plano](https://developer.pagbank.com.br/reference/alterar-plano) |
| Inativar plano | [inativar-plano](https://developer.pagbank.com.br/reference/inativar-plano) |
| Objeto plano | [objeto-plano](https://developer.pagbank.com.br/reference/objeto-plano) |
| Criar assinante | [criar-assinante](https://developer.pagbank.com.br/reference/criar-assinante) |
| Listar assinantes | [listar-assinantes](https://developer.pagbank.com.br/reference/listar-assinantes) |
| Alterar pagamento do assinante | [alterar-dados-de-pagamento-do-assinante](https://developer.pagbank.com.br/reference/alterar-dados-de-pagamento-do-assinante) |
| Criar assinatura | [criar-assinatura](https://developer.pagbank.com.br/reference/criar-assinatura) |
| Listar assinaturas | [listar-assinaturas](https://developer.pagbank.com.br/reference/listar-assinaturas) |
| Consultar assinatura | [consultar-assinatura](https://developer.pagbank.com.br/reference/consultar-assinatura) |
| Cancelar assinatura | [cancelar-assinatura](https://developer.pagbank.com.br/reference/cancelar-assinatura) |
| Faturas de uma assinatura | [listar-faturas-de-assinatura](https://developer.pagbank.com.br/reference/listar-faturas-de-assinatura) |
| Pagamentos de uma fatura | [listar-pagamento-da-fatura](https://developer.pagbank.com.br/reference/listar-pagamento-da-fatura) |
| Estorno | [criar-estorno-de-pagamento](https://developer.pagbank.com.br/reference/criar-estorno-de-pagamento) |
| Códigos de erro | [codigos-de-erros-assinaturas](https://developer.pagbank.com.br/reference/codigos-de-erros-assinaturas) |
| Webhooks | [webhooks-assinaturas](https://developer.pagbank.com.br/reference/webhooks-assinaturas) |
| Assinatura do webhook | [validacao-de-autenticidade](https://developer.pagbank.com.br/reference/validacao-de-autenticidade) |
| Chave pública do webhook | [consultar-chave-publica](https://developer.pagbank.com.br/reference/consultar-chave-publica) (`GET /public-keys/{type}`) |
| Consultar URL de notificação | [consultar-preferencias-notificacoes](https://developer.pagbank.com.br/devpagbank/reference/consultar-preferencias-notificacoes) (`GET /preferences/notifications`) |
| Alterar URL de notificação | [alterar-preferencias-notificacoes](https://developer.pagbank.com.br/devpagbank/reference/alterar-preferencias-notificacoes) (`PUT /preferences/notifications`) |

Cartões de teste: [testar-sua-integracao-pagamentos-recorrentes](https://developer.pagbank.com.br/reference/testar-sua-integracao-pagamentos-recorrentes) (CVV `123`, validade `12/2026`; consultada em 2026-12-06).

## Observado

Comportamento observado em requisições ao sandbox e à produção (a data fica em cada item)
e em consultas `GET` no sandbox (2026-12-05), resumido em [`PENDENCIAS-PAGBANK.md`](PENDENCIAS-PAGBANK.md).
