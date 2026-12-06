# Segurança

### Nunca versione segredos

**Por quê**: o token e a chave privada do Connect movimentam dinheiro em nome da conta.

**Como aplicar**: credenciais só por variável de ambiente ou `.env` local (ignorado pelo Git). Segredo vazado: revogue primeiro, limpe o histórico depois.

**Como verificar**: job `security` do CI (varredura de segredos); `.gitignore` coberto por `spec/conventions/ai_config_spec.rb`.

### Mantenha as dependências auditadas

**Por quê**: advisory conhecido em ferramenta de desenvolvimento também chega ao CI.

**Como aplicar**: aceite os PRs semanais do Dependabot; rode `just audit` antes do PR.

**Como verificar**: `bundler-audit` no job `security`.

### Nunca registre dado pessoal nem credencial em log

**Por quê**: logs de CI e do consumidor são copiados e retidos fora do nosso controle.

**Como aplicar**: não imprima corpo de requisição nem header `Authorization`; sem `puts`/`p`/`pp` em `lib/`.

**Como verificar**: `spec/conventions/lib_spec.rb`.

### Filtre antes de entregar qualquer coisa ao consumidor

**Por quê**: requisições levam o cartão cifrado e o CVV; respostas trazem token do cartão, dígitos, e-mail e CPF.

**Como aplicar**: o gancho `on_request` e as exceções só recebem dados já filtrados (`docs/ESPECIFICACAO.md` §9). Na dúvida, filtre.

**Como verificar**: spec do filtro com cada campo, inclusive aninhado.

### Mascare valor sensível repetido em qualquer tipo JSON

**Por quê**: a revisão do transporte achou que o filtro só limpava String; um telefone enviado como número voltava legível sob outra chave.

**Como aplicar**: String é apagada por trecho; número, só quando igual ao valor inteiro, para um ano não apagar valores em centavos.

**Como verificar**: `spec/pagbank_sdk/observability_spec.rb`, número repetido sob outra chave.

### Faça toda requisição passar pelo `Transport`

**Por quê**: um segundo caminho HTTP nasceria sem filtro, sem gancho e com o retry padrão do `net/http`.

**Como aplicar**: só `lib/pagbank_sdk/http.rb` usa `Net::HTTP`; recursos e Connect chamam o `Transport`.

**Como verificar**: `spec/conventions/protocol_spec.rb`.

### Esconda credenciais de todas as formas de exibição

**Por quê**: no Connect, `Data` define o próprio `pretty_print`: redefinir só `inspect` deixaria `pp` mostrar token e challenge.

**Como aplicar**: objeto com credencial redefine `inspect`, `to_s` e, se for `Data`, `pretty_print`. Chave PEM é lida com senha vazia, para o OpenSSL não abrir prompt no terminal.

**Como verificar**: `spec/pagbank_sdk/connect_spec.rb`.

### Apague o CVV com qualquer tamanho

**Por quê**: decisão do dono no W3: o CVV é dado de extrema sensibilidade. O mínimo de 4 caracteres do filtro deixava um CVV de 3 dígitos passar quando a API o repetia sob outra chave.

**Como aplicar**: o mínimo de tamanho não vale para `security_code`, `cvv` e `cvc`, sem diferenciar caixa na chave; apague o valor em texto e número, com e sem zeros à esquerda (a revisão do W3 achou `"047"` voltando legível como `"47"`). Na dúvida entre perder um dado do log e expor o CVV, apague.

**Como verificar**: `spec/pagbank_sdk/observability_spec.rb`, "an echoed CVV".

### Apague o termo de busca com qualquer tamanho

**Por quê**: decisão do dono no W4: o termo é CPF, nome ou e-mail, e o mínimo de 4 caracteres do filtro deixava um nome curto passar quando a API o repetia.

**Como aplicar**: termo vai em `terms:` do `Filter`, nunca em `secrets:`; abaixo de 4 caracteres, só palavra ou número inteiro. Nem a mensagem de `ArgumentError` o cita.

**Como verificar**: `spec/pagbank_sdk/resources/customers_spec.rb`, grupo `#search`.

### Mascare as formas que o termo toma no caminho

**Por quê**: revisão do W4: o HTTP apara os espaços do header, e o termo `"Ana "` voltava como `Ana`, legível; um CPF formatado podia voltar só com dígitos.

**Como aplicar**: `Filter#term_forms`: como veio, sem espaços nas bordas e, para CPF e CNPJ, com e sem pontuação. O stub de eco imita o servidor, não a String enviada. Se a gem muda o termo antes de enviar (`search` tira os acentos, D-10), o termo digitado vai em `terms:` do `Transport`, e as duas formas são apagadas.

**Como verificar**: `spec/pagbank_sdk/resources/customers_spec.rb`, grupo `#search`.

### Não encadeie exceção que cita dado

**Por quê**: a causa automática do Ruby leva URL com query (rede) ou o valor recusado (`JSON.generate`) para o coletor de erros do consumidor. A revisão do W8 achou o mesmo na releitura do corpo: um `to_json` próprio e quebrado fazia o `JSON::ParserError` citar o payload.

**Como aplicar**: ao converter exceção em erro da gem, use `cause: nil` e monte a mensagem sem a mensagem original; no `logger.warn`, só o nome da classe.

**Como verificar**: `spec/pagbank_sdk/transport_spec.rb` confere `cause` nulo.

### Não exponha detalhes de quem usa a gem

**Por quê**: o repositório será público; a primeira versão da especificação trazia o namespace real de idempotência, o nome do repositório privado e caminhos locais.

**Como aplicar**: vetores e exemplos com valores fictícios; nada de nomes de repositório privado, caminhos de máquina ou ids reais.

**Como verificar**: antes do PR, `git grep -nE '/home/[a-z]|~/workspace' -- ':!docs/rules/security.md'` não acha nada; revisão procura nomes de aplicações e empresas.

### Exija o tipo da chave ao verificar assinatura

**Por quê**: `OpenSSL::PKey.read` aceita qualquer algoritmo e `verify` segue o tipo da chave: uma chave RSA validaria uma assinatura que não é a ECDSA documentada. Chave cifrada sem senha informada ainda abre prompt no terminal.

**Como aplicar**: confira a classe da chave (`OpenSSL::PKey::EC`), recuse a que tem a parte privada (erro de configuração que passaria despercebido), passe senha vazia ao `read` e devolva `false` para qualquer entrada externa inválida, tratando cada assinatura da lista em separado.

**Como verificar**: `spec/pagbank_sdk/webhook/signature_spec.rb`.

### Valide o payload como ele será enviado

**Por quê**: a revisão do W3 achou que a checagem de `security_code` olhava só os objetos Ruby: um objeto com `to_json` próprio, ou `billing_info` como um único `Hash`, enviava o CVV como Integer sem erro.

**Como aplicar**: validação de conteúdo do payload usa o `check:` do `Transport`, que recebe o JSON serializado já lido, antes da requisição.

**Como verificar**: `spec/pagbank_sdk/resources/customers_spec.rb`, grupo `security_code`.

### Valide a resposta antes de notificar o gancho

**Por quê**: o `Connect` validava `access_token` e decifrava depois do `Transport`: o log mostrava 200 sem erro para uma chamada que levantou, e o erro saía sem `status`.

**Como aplicar**: conferência extra do corpo de uma resposta usa o `read:` do `Transport`, aplicado pelo `ResponseParser` antes do `on_request`; não notifique de novo nem levante depois do `call`.

**Como verificar**: `spec/pagbank_sdk/connect_spec.rb`, "reports status and error once".

### Recuse credencial mal formada na construção

**Por quê**: `client_secret` lido de arquivo, com quebra de linha, só falhava na requisição, como `ArgumentError` cru do `net/http`, sem passar pelo gancho; vazio virava header vazio.

**Como aplicar**: toda credencial que vira header é conferida no construtor (String, `\A[[:graph:]]+\z`), sem `strip` silencioso; a mensagem cita o nome do parâmetro, nunca o valor.

**Como verificar**: `spec/pagbank_sdk/connect_spec.rb`, grupo "client credentials".

### Confira o tipo do campo que a gem devolve

**Por quê**: `expect:` do `Transport` só confere se o campo não é vazio; `public_key` numérico ou objeto voltava ao consumidor, e toda assinatura era recusada sem erro.

**Como aplicar**: valor devolvido como String é conferido com `is_a?(String)`, pelo `read:` quando o erro precisa de `status`.

**Como verificar**: `spec/pagbank_sdk/webhook/public_key_spec.rb`.

### Confira o CVV em toda escrita que leva cartão

**Por quê**: decisão do dono no W5: a especificação só citava os assinantes, mas a assinatura também leva `security_code`, em `payment_method[]` e em `customer.billing_info[]`; um Integer perderia o zero à esquerda sem erro.

**Como aplicar**: endpoint novo com cartão chama `Resources::Base#check_security_codes` no `check:` do `Transport`, em cada caminho do payload que leve `card`.

**Como verificar**: `spec/pagbank_sdk/resources/subscriptions_spec.rb` e `customers_spec.rb`.
