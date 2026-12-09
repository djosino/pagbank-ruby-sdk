# Git

### Integre na main só por pull request

**Por quê**: a `main` precisa de revisão e CI verde; push direto pula as duas.

**Como aplicar**: trabalhe em branch (a única exceção é o commit `chore(release)` que o workflow manual `Release` faz na `main`, veja [`release.md`](release.md)); `bin/setup` ativa o hook `pre-push`; o agente tem `git push origin main` negado. No GitHub, o ruleset `main` exige PR e os checks do CI, sem bypass.

**Como verificar**: `spec/conventions/hooks_spec.rb` (hook) e `spec/conventions/ai_config_spec.rb` (deny do agente).

### Mude os checks obrigatórios no mesmo PR que muda um job do CI

**Por quê**: o ruleset `main` exige os checks pelo nome (`Lint`, `Test (Ruby 3.3)`...). Job renomeado ou Ruby trocado na matriz deixa o nome antigo obrigatório para sempre ("Expected — Waiting") e trava todo PR; job novo fora da lista entra sem ser exigido. O ruleset também é `strict` (branch atualizada com a `main`) e só aceita check publicado pelo GitHub Actions (`integration_id` 15368), para que outro app ou token não marque um check como verde.

**Como aplicar**: ao mudar `name`, id ou matriz de um job do `ci.yml`, atualize `.github/required-checks.yml` e o ruleset no mesmo PR, com o comando de [`CONFIGURACAO-GITHUB.md`](../CONFIGURACAO-GITHUB.md). O dono aplica no ruleset logo antes do merge, porque o PR que renomeia o job ainda publica o nome novo.

**Como verificar**: `spec/conventions/required_checks_spec.rb` compara o espelho com os nomes que o `ci.yml` publica. O espelho contra o ruleset real é conferido à mão (sem rede nas specs; veja [`DEBITOS.md`](../DEBITOS.md)).

### Escreva commits convencionais

**Por quê**: o histórico legível alimenta o changelog e o release.

**Como aplicar**: `tipo(escopo)!: descrição`, tipo e escopo em inglês, descrição em pt-BR minúscula.

**Como verificar**: hook `commit-msg`, exercitado em `spec/conventions/hooks_spec.rb`.

### Nunca pule os hooks

**Por quê**: `--no-verify` desliga a única barreira local quando a proteção de branch não existe.

**Como aplicar**: corrija o que o hook reclamou.

**Como verificar**: `Bash(*--no-verify*)` está negado em `.claude/settings.json`.
