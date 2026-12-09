# Fidelidade à API

### Implemente só o que tem fonte

**Por quê**: campo inventado só falha com dinheiro de verdade.

**Como aplicar**: fontes aceitas: página oficial listada em [`../REFERENCIAS.md`](../REFERENCIAS.md) e comportamento observado registrado em [`../PENDENCIAS-PAGBANK.md`](../PENDENCIAS-PAGBANK.md). Cite a URL no código e no PR.

**Como verificar**: revisão do PR recusa campo sem referência; skill `/sync-spec`.

### O observado vale mais que a documentação

**Por quê**: a doc manda `x-idempotency-key`, o sandbox recusa; só `idempotency-key` funciona (2026-08-01).

**Como aplicar**: siga o observado, comente o motivo e registre a divergência na pendência.

**Como verificar**: `spec/conventions/protocol_spec.rb`.

### Antes de atribuir um 403 ao token, confirme que a rota existe

**Por quê**: o 403 de `GET /public-keys?type=webhook` ficou registrado como "o token
precisa de outro escopo" (P-10). A causa era a rota: `validacao-de-autenticidade` põe o
tipo na query, `consultar-chave-publica` no caminho, e só `/public-keys/webhook` existe. O
gateway do PagBank responde 403 a rota inexistente, com qualquer token (issue #54,
2026-12-06).

**Como aplicar**: 403 com `x-amzn-errortype` (`MissingAuthenticationTokenException`,
`IncompleteSignatureException`) ou mensagem sobre o header `Authorization` indica rota
inexistente, não permissão. Repita a mesma requisição sem `Authorization`: a rota que
existe responde 401. Quando páginas oficiais divergem na forma da requisição (query ou
caminho, host), meça cada forma, uma variante por vez, e use a que tem página e respondeu;
forma que só foi observada, sem página, não entra sem decisão do mantenedor. Registre a
tabela das variantes em `docs/PENDENCIAS-PAGBANK.md`.

**Como verificar**: `spec/pagbank_sdk/webhook/public_key_spec.rb` ("sends the type in the
path, without a query"); revisão do PR confere que todo 403 registrado em
`PENDENCIAS-PAGBANK.md` traz o `x-amzn-errortype` e a resposta sem `Authorization`.

### Leia o código do erro antes de mexer na forma da requisição

**Por quê**: no sandbox, `POST /oauth2/token` do Connect respondeu 404 com qualquer
combinação de headers, o que parecia rota ou host errado. O corpo trazia `41013
not_found_url`, que a página de códigos explica: a URL da chave pública não está cadastrada
para a conta. Mudar um campo do corpo por vez provou que a forma da gem estava certa:
`scope` e `grant_type` errados davam 400 `41001` antes do 41013 (issue #55, 2026-12-07).

**Como aplicar**: 4xx com `error_messages[].code` vem da aplicação, não do gateway: a rota
existe. Procure o código na página de códigos de erro da API antes de trocar host, caminho
ou corpo. Quando o sucesso depende de cadastro fora da gem, confirme a forma pela ordem dos
erros: varie um campo do corpo por vez e veja se o erro passa a ser de validação
(`parameter_name`). Registre código, significado e página em `docs/PENDENCIAS-PAGBANK.md`.
Script de medição imprime o corpo de erro inteiro, que não traz segredo, e os nomes dos
headers por `response.to_hash.keys` (`each_header.map(&:first)` chama `first` na String do
nome e esconde a resposta atrás de um `NoMethodError`).

**Como verificar**: `spec/pagbank_sdk/connect_spec.rb` ("keeps the code of a public key URL
not registered for the account in the error"); revisão do PR confere que todo 4xx
registrado em `PENDENCIAS-PAGBANK.md` traz o código e a página que o explica.

### Meça webhook com notificação real e receptor próprio, não pelo exemplo da página

**Por quê**: o exemplo de `webhooks-assinaturas` tem `env` `"qa"`, `links` no topo e
nenhum `current_invoice`; o sandbox mandou `"sandbox"`, `links` só em `resource`, `date` no
topo de `customer.billing_info.updated` e o pagamento em `current_invoice.payments` (issue
#58, 2026-12-08). Leitor escrito pelo exemplo (P-16) passou meses como `[ASSUMPTION]`.

**Como aplicar**: o receptor da medição (fora do repositório) guarda o corpo cru e os
headers e confere a assinatura com a própria gem antes de qualquer parse; imprime nomes de
header e a árvore de chaves com tipos, nunca nome, e-mail, cartão ou URL. A URL de
notificação se cadastra por `PUT /preferences/notifications`: leia e salve a original com o
`GET` antes e restaure no fim. No sandbox, o cartão de teste vai com o número puro em
`billing_info.card` (exemplo de `criar-assinatura`), sem cifrar no navegador. Escolha o
cartão de teste pelo comportamento em D0 e DN na página de testes (há cartão que aprova a
primeira cobrança e nega a recorrência). Antes de disparar, confira que cada desfecho
possível distingue as hipóteses: no #58, trocar o cartão do assinante para um que nega
tudo, com a assinatura num cartão que nega a recorrência, deixou sem resposta qual cartão a
recorrência cobra (as duas hipóteses negam). Uma pergunta por assinante. Registre o tempo e
a ordem das entregas: elas não seguem a ordem dos eventos, e a retentativa automática chega
horas depois (no sandbox, 05:02 do dia seguinte), então o receptor e o túnel ficam no ar
até a próxima cobrança. Token mascarado (`CARD_` + caracteres + `*`) não casa com o formato
de id: o script de fixtures também o troca.

**Como verificar**: `spec/pagbank_sdk/webhook_spec.rb` ("observed sandbox notifications")
lê as fixtures de `spec/fixtures/webhook/`; revisão do PR confere que todo leitor de
webhook novo cita uma fixture observada ou está marcado `[ASSUMPTION]`.

### Na dúvida não validada por requisição, siga a documentação oficial

**Por quê**: decisão do mantenedor (2026-12-05), depois de a paginação de pagamentos da fatura ser presumida igual à das outras listagens sem teste.

**Como aplicar**: sobre requisição e retorno, o que foi validado por requisição prevalece; o resto segue a página oficial, tratada como verdadeira. Não estenda o observado em um endpoint a outro.

**Como verificar**: revisão do PR confere cada comportamento contra a página citada ou o registro em `docs/PENDENCIAS-PAGBANK.md`.

### Meça cada endpoint em separado e varie um fator por vez

**Por quê**: o registro de planos dizia que o filtro `reference_id` seguia "as mesmas regras
das assinaturas"; a medição da issue #61 (2026-12-06) mostrou `.` recusado em `POST /plans`
(aceito em `POST /subscriptions`), filtro de planos sem 400 e filtro vazio sem os planos
sem `reference_id`. Na mesma medição, a variante de controle juntava `.`, `_` e maiúscula,
foi recusada inteira e uma segunda rodada de escritas foi preciso para isolar o `.`.

**Como aplicar**: o que foi medido em um endpoint não vale para outro, mesmo com o mesmo
campo e a mesma mensagem de erro. Em teste de valores aceitos, o controle usa só
caracteres já confirmados naquele endpoint (`[a-z0-9-]`) e cada variante muda um único
caractere. Registre em `docs/PENDENCIAS-PAGBANK.md` o endpoint, a codificação da query e a
data de cada fato.

**Como verificar**: revisão do PR confere que cada fato novo em `PENDENCIAS-PAGBANK.md`
cita o endpoint em que foi medido e que o plano de testes isola as variantes.

### Dê classe própria a todo status de erro observado e documente-a no mesmo PR

**Por quê**: o 422 `inactivated_plan` de `POST /subscriptions` (medição da issue #61) não
estava no `STATUS_ERRORS` e caía na base `Error`, sem aviso: quem chama não separava uma
recusa definitiva de erro de rede ou de servidor, que numa escrita querem dizer "resultado
desconhecido" (issue #66). A página `codigos-de-erros-assinaturas` não cita o 422.

**Como aplicar**: status de erro registrado em `docs/PENDENCIAS-PAGBANK.md` e ausente do
`ResponseParser::STATUS_ERRORS` ganha subclasse de `Error` e linha nas tabelas de erros da
§8 de `docs/ESPECIFICACAO.md` e do README, com `CHANGELOG.md` em "Alterado" (muda a classe
levantada). A classe vale para o status em todo endpoint (o parser não conhece o endpoint),
mas o que ele garante ("nada criado") só é escrito para o endpoint medido. Recusa sem
`parameter_name` não reaproveita `ValidationError`, que quem chama usa para erro de campo.

**Como verificar**: `spec/conventions/errors_spec.rb` exige cada classe de erro e cada
status do `STATUS_ERRORS` nas duas tabelas, na linha da própria classe, e recusa status
listado que o parser não mapeia; `spec/pagbank_sdk/error_spec.rb` fixa o mapa. Status visto
no sandbox e esquecido no mapa é revisão do PR.

### Fixe host de ambiente só com página oficial e decisão registrada

**Por quê**: `ambientes-disponiveis` não lista Assinaturas; o host de produção
(`api.assinaturas.pagseguro.com`) vem só da página de criptografia (P-1). Trocar por
`api.pagseguro.com` "porque é o host geral" mandaria toda chamada de produção para outra API.
O mesmo vale para o Connect (P-11), cujas páginas divergem.

**Como aplicar**: host novo ou trocado em `SUBSCRIPTION_HOSTS` ou `Connect::HOSTS` só com a
URL da página no comentário e a decisão do mantenedor, datada, na pendência; sem isso, o
ambiente não existe e o consumidor passa `base_url`. Nunca chame produção para confirmar.

**Como verificar**: `spec/conventions/protocol_spec.rb` exige cada host fixado citado em
`docs/PENDENCIAS-PAGBANK.md`.

### Tire o caminho de cada campo do schema daquele objeto

**Por quê**: o pagamento da fatura não tem `amount` no topo, como fatura e estorno: o valor vem em `invoice.amount.value`. Presumir a mesma forma faria o valor chegar `nil`.

**Como aplicar**: antes de criar um leitor, abra a página que devolve o objeto; sem schema, marque `[ASSUMPTION]`.

**Como verificar**: `spec/pagbank_sdk/record_spec.rb`.

### Devolva nil no campo de resposta que se sabe errado, não o repasse

**Por quê**: com `reference_id`, o `result_set.total` de `GET /customers` conta todos os
assinantes (D-8), e `search_by_reference_id` o entregava como quantidade de achados. Um
número plausível e errado engana mais que `nil`, e só o comentário e o README avisavam.

**Como aplicar**: divergência registrada em `docs/PENDENCIAS-PAGBANK.md` que torna um campo
falso naquele endpoint ou filtro vira `nil` no valor devolvido, com comentário citando a
divergência e entrada em "Alterado" do `CHANGELOG.md`. Não estenda o erro a outro filtro sem
observação: confirme antes (como o `total` com `q`, P-23).

**Como verificar**: `spec/pagbank_sdk/resources/customers_spec.rb` ("returns no total, as
result_set.total ignores the filter"); no resto, revisão do PR confere cada divergência de
campo em `PENDENCIAS-PAGBANK.md` contra o valor devolvido.

### Marque toda suposição como ASSUMPTION

**Por quê**: ambiguidade resolvida em silêncio vira bug que ninguém sabe que escolheu.

**Como aplicar**: `[ASSUMPTION <url>]` no código e linha em `docs/PENDENCIAS-PAGBANK.md`.

**Como verificar**: revisão do PR; a lista de pendências é testada no sandbox antes do release.
