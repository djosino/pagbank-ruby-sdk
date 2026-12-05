# Changelog

Formato [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/); versões em
[SemVer](https://semver.org/lang/pt-BR/).

## [Unreleased]

### Adicionado

- `PagBankSDK::Client`: token, `environment` ou `base_url` (só `https`), timeouts, `logger`
  e `on_request`; sem retry e sem seguir redirect.
- Erros tipados sob `PagBankSDK::Error`, com `status`, `body`, `errors` e `fields`.
- Gancho `on_request` com cartão e dado pessoal já mascarados.
- `PagBankSDK::IdempotencyKey.for`: chave determinística (UUID v5 sem hífens). O
  `idempotency_namespace` do cliente precisa ser um UUID.
- Objetos de leitura `Plan`, `Customer`, `Subscription`, `Invoice`, `Payment` e `Refund`,
  constantes em `PagBankSDK::Status` e `PagBankSDK::Card.security_code`.
- `PagBankSDK::Webhook`: `parse` do evento, constantes em `Events`, `valid_signature?` do
  `x-payload-signature` e `fetch_public_key`.
- `PagBankSDK::Connect`: `#challenge` (token e challenge já decifrado, sem cache),
  `.decrypt` (RSA-OAEP SHA-256) e `.public_key_for`. `X_CLIENT_SECRET` ecoado pela API é
  mascarado.
