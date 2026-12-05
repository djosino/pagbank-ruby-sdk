# Changelog

Formato [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/); versões em
[SemVer](https://semver.org/lang/pt-BR/).

## [Unreleased]

### Adicionado

- `PagBankSDK::Client`: token, `environment` ou `base_url` (só `https`), timeouts, `logger`
  e `on_request`; sem retry e sem seguir redirect.
- Erros tipados sob `PagBankSDK::Error`, com `status`, `body`, `errors` e `fields`.
- Gancho `on_request` com cartão e dado pessoal já mascarados.
