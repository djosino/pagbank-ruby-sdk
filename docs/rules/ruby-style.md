# Estilo Ruby

### Use só a stdlib no runtime

**Por quê**: a gem roda dentro de aplicações (Rails inclusive) que têm as próprias dependências; dependência de runtime pode conflitar com as delas.

**Como aplicar**: só os `require` listados na §2 da especificação. Ferramentas ficam em `Gemfile`, grupo de desenvolvimento. `logger`, `bigdecimal` e `base64` não são stdlib no Ruby 4.0: não use em `lib/`.

**Como verificar**: o gemspec não tem `add_dependency`; `spec/conventions/stdlib_spec.rb` limita os `require` de `lib/` e carrega a lib sem gems; `just ci` e o job `package` do CI.

### Escreva código em inglês e documentação em pt-BR

**Por quê**: padrão das SDKs do mantenedor; identificadores em inglês evitam acentos no código.

**Como aplicar**: identificadores, mensagens de erro e `describe`/`it` em inglês. README e `docs/` em pt-BR com acentuação correta.

**Como verificar**: revisão do PR; RuboCop cobre o formato (aspas simples, linha de 90, vírgula final).

### Comente só o porquê não óbvio

**Por quê**: comentário que repete o código envelhece e engana.

**Como aplicar**: um comentário curto quando o motivo não aparece no código (limite da API, URL da documentação).

**Como verificar**: revisão do PR.
