# Git

### Integre na main só por pull request

**Por quê**: a `main` precisa de revisão e CI verde; push direto pula as duas.

**Como aplicar**: trabalhe em branch (a única exceção é o commit `chore(release)` que o workflow manual `Release` faz na `main`, veja [`release.md`](release.md)); `bin/setup` ativa o hook `pre-push`; o agente tem `git push origin main` negado.

**Como verificar**: `spec/conventions/hooks_spec.rb` (hook) e `spec/conventions/ai_config_spec.rb` (deny do agente).

### Escreva commits convencionais

**Por quê**: o histórico legível alimenta o changelog e o release.

**Como aplicar**: `tipo(escopo)!: descrição`, tipo e escopo em inglês, descrição em pt-BR minúscula.

**Como verificar**: hook `commit-msg`, exercitado em `spec/conventions/hooks_spec.rb`.

### Nunca pule os hooks

**Por quê**: `--no-verify` desliga a única barreira local quando a proteção de branch não existe.

**Como aplicar**: corrija o que o hook reclamou.

**Como verificar**: `Bash(*--no-verify*)` está negado em `.claude/settings.json`.
