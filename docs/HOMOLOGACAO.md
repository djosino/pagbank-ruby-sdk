# Homologação

Como medir a gem contra a API real (sandbox e, depois, produção) sem refazer o que já foi
feito. Os fatos medidos ficam em [`PENDENCIAS-PAGBANK.md`](PENDENCIAS-PAGBANK.md); o que
falta, em [`DEBITOS.md`](DEBITOS.md). Este arquivo guarda o **como**: quem roda, com que
variáveis, com que scripts e em que ordem.

## Regras de toda medição

- **Quem roda é o mantenedor.** O agente escreve o script e lê a saída; não lê `.env` nem
  chaves e não recebe token (`AGENTS.md`). Rode com
  `bundle exec ruby -Ilib <script> | tee <saida>` e entregue o caminho da saída.
- **Variáveis de ambiente** (no `.env` local, nunca versionado):

  | Variável | Uso |
  |---|---|
  | `PAGBANK_SANDBOX_TOKEN` | token de Assinaturas do sandbox (não `PAGBANK_TOKEN`, nome usado nos exemplos do README) |
  | `PAGBANK_PRODUCTION_TOKEN` | token de produção, só na homologação de produção |
  | `PAGBANK_CONNECT_CLIENT_ID` / `PAGBANK_CONNECT_CLIENT_SECRET` | aplicação Connect |
  | `PAGBANK_CONNECT_PRIVATE_KEY_PATH` | caminho do PEM da chave privada RSA do Connect |

  Carregue com `set -a; source .env; set +a`. Não use `! export` numa sessão de agente: o
  valor fica no transcript.
- **Saída sem segredo.** Script imprime nomes de campo, tipos, tamanhos, códigos de erro e
  impressões digitais SHA-256 truncadas; nunca token, challenge, chave, cartão, e-mail ou
  nome. Corpo de erro do PagBank pode sair inteiro (só código e descrição). Nomes de header
  por `response.to_hash.keys`.
- **Ruby do terminal do mantenedor** pode ser mais novo que o do CI (4.0 em 2026-12-06), em
  que `require 'base64'` falha: use `unpack1('m0')` e `pack('m0')`, como a gem.
- **Escrita só com autorização** do mantenedor, uma por vez, com `ensure` que desfaz o que o
  script criou (inativar plano, cancelar assinatura, restaurar preferência). Ids só em
  memória.
- **Saídas e logs não entram no repositório.** O que vale fica resumido em
  `PENDENCIAS-PAGBANK.md`, com ambiente, data e endpoint.
- **Produção:** agente nunca chama. O mantenedor roda os mesmos scripts com o token de
  produção, depois da 1.0 (decisão de 2026-12-06).

## Estado por área

| Área | Issue | Sandbox | Produção |
|---|---|---|---|
| Assinaturas, planos, assinantes, faturas | #61 e anteriores | medido (seções de 2026-12-05 e 2026-12-06 em `PENDENCIAS-PAGBANK.md`); faltam P-23 e P-24 | P-1, P-5, P-20, P-21, P-22 |
| Webhook | #54, #58 | assinatura e payload conferidos em notificação real (2026-12-08 e 2026-12-09) | host da chave (P-10) |
| Chave pública de cartão | W8 | `public_keys.create` não validado (P-8, P-15) | idem |
| Connect challenge | #55 | URL da chave pública enviada para cadastro em 2026-12-09; aguardando aprovação | URL cadastrada no painel (abaixo) |

## Assinaturas

Leituras pagináveis, `create_or_find` e filtros foram medidos com scripts que usam
`client.request`, guardam ids só em memória e desfazem as escritas no `ensure` (issue #61).
Antes de medir um endpoint, releia a rule "Meça cada endpoint em separado e varie um fator
por vez" em [`rules/api-fidelity.md`](rules/api-fidelity.md).

## Webhook

Receptor próprio fora do repositório, atrás de um túnel, que guarda o corpo cru e os
headers e confere a assinatura com a própria gem antes do parse. A URL de notificação se
cadastra por `PUT /preferences/notifications`: salve a original com o `GET` antes e
restaure no fim. Procedimento completo e armadilhas (cartões de teste, ordem das entregas,
retentativa no dia seguinte) na rule "Meça webhook com notificação real e receptor
próprio" de [`rules/api-fidelity.md`](rules/api-fidelity.md); resultados em
`PENDENCIAS-PAGBANK.md`, seção "Notificação real no sandbox".

## Connect challenge

O challenge só é emitido depois que o PagBank sabe de onde buscar a chave pública da
aplicação. Sem isso, `POST /oauth2/token` responde 404 `41013 not_found_url` com qualquer
combinação de `X_CLIENT_*` (medido em 2026-12-07 e de novo em 2026-12-09). Ter aplicação,
credenciais e par RSA não basta, e as chaves de cartão e de webhook não têm relação.

Scripts:

| Script | Faz |
|---|---|
| [`script/homologacao/connect_public_key.rb`](../script/homologacao/connect_public_key.rb) | `serve`: endpoint da chave pública em `127.0.0.1`, com log de cada acesso; `write`: grava o JSON para hospedagem estática; `check URL`: confere status, `Content-Type`, campos e impressão digital da chave servida |
| [`script/homologacao/connect_challenge.rb`](../script/homologacao/connect_challenge.rb) | `POST /oauth2/token` cru e `Connect#challenge` da gem, com e sem `X_CLIENT_*`; imprime campos, tipos, `token_type`, `expires_in`, `scope`, decifração e códigos de erro. Só emite token, sem escrita |

### 1. Par RSA

RSA de 2048 bits ou mais; pública em X.509 (SPKI), privada em PKCS#8, sem senha
([guia](https://developer.pagbank.com.br/docs/connect-challenge)). O challenge vem cifrado
com RSA-OAEP, SHA-256 no hash e no MGF1. `Connect.private_key` recusa o que não serve.

### 2. Endpoint da chave pública

Formato do guia: `GET`, `Content-Type: application/json`, corpo
`{"public_key": "<chave pública .pem>", "created_at": <timestamp long>}`. O guia não diz se
o PEM leva cabeçalhos (o exemplo Node usa PEM, o Java só o base64): o script serve o PEM
com cabeçalhos por padrão, e `--format base64` troca, se vier `41015` ou `41016`.
`created_at` é o `mtime` do arquivo da chave, em milissegundos.

A URL precisa ser **estável**: o cadastro no sandbox leva até 2 dias úteis e o guia não diz
quando o PagBank busca a chave (na aprovação, a cada token ou nos dois). Opções:

- **ngrok com domínio estático** (o plano gratuito tem um): terminal A com
  `connect_public_key.rb serve | tee -a <log>`, terminal B com
  `ngrok http 8787 --url=https://<dominio>` (em agentes antigos, `--domain=<dominio>`).
  O ngrok gratuito mostra página de aviso a User-Agent de navegador; se o log mostrar o
  PagBank buscando com um, troque de hospedagem.
- **Hospedagem estática** que sirva `.json` como `application/json` (GitHub Pages serve):
  `connect_public_key.rb write` e publique o arquivo. Não precisa de máquina ligada. Gist
  raw serve `text/plain` e não serve.

Antes de cadastrar, rode `connect_public_key.rb check https://<url>` e espere `OK` com a
mesma impressão digital SPKI que o `serve` imprimiu.

### 3. Cadastro da URL

- **Sandbox:** formulário Pipefy do guia, intitulado "Liberação 18x Checkout e Link /
  Connect Challenge / Desligamento 3DS e Liveness". Em "Selecione a API utilizada", as
  opções são API PIX, API de Transferência e Liberação de parcelamento em 18x: escolha
  **API de Transferência** (o guia liga o challenge e o certificado digital a ela). A
  pergunta "Qual opção que deseja liberação?" só lista opções de 18x e não se aplica.
  Campos: nome da empresa, e-mail da conta do token do sandbox e a URL. Prazo: até 2 dias
  úteis. Enviado em 2026-12-09.
- **Produção:** painel do PagBank, Vendas > Integrações; o guia diz que o efeito é
  imediato. A URL de produção pode ser a mesma hospedagem, com o par de produção.

### 4. Medição

Com a aprovação e o endpoint no ar:

```sh
bundle exec ruby -Ilib script/homologacao/connect_challenge.rb sandbox | tee <saida>
```

| Resultado | Significado e ação |
|---|---|
| 200 com `access_token` e `challenge`, decifração ok | registrar campos, `token_type`, `expires_in`, `scope` e tamanhos em `PENDENCIAS-PAGBANK.md` (P-11); tirar o `[ASSUMPTION]` de `Connect#challenge` e pagar o débito |
| `41013 not_found_url` | URL ainda não cadastrada para a conta do token; conferir o e-mail informado no cadastro |
| `41014` | URL sem o retorno esperado: ver no log do `serve` se houve acesso (sem acesso, túnel caído) |
| `41015` / `41016` | formato ou chave inválidos: subir o `serve` com `--format base64` e repetir |
| 400 `41001` | corpo recusado: a forma da gem mudou ou a API mudou (ver P-11) |

O log do `serve` mostra se o PagBank busca a chave a cada token; registre isso também.

### 5. Validade do token

O guia e `codigos-de-erro-certificado-digital` dão 30 s; o exemplo de `obter-access-token`
dá `expires_in` 300. Só se mede usando o token em `POST /certificates`, escrita que cria
certificado mTLS e invalida o anterior na hora. Exige autorização do mantenedor e plano à
parte; a gem não guarda o token, então a medição só muda a documentação.

## Homologação de produção

Pendências que só produção resolve (todas em `DEBITOS.md`): host de Assinaturas (P-1),
campos de fatura (P-5) e de assinatura (P-20), listagem logo após falha (P-21), filtro
`reference_id` (P-22), host da chave do webhook (P-10) e o Connect com a URL cadastrada no
painel. Use os mesmos scripts com `PAGBANK_PRODUCTION_TOKEN` e registre cada fato com
ambiente e data.
