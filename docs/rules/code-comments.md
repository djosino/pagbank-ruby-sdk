# Comentários

### Escreva o porquê vigente, não a história do código

**Por quê**: comentários que narram story e revisão envelhecem e passam a enganar; o mantenedor já viu isso acontecer em outro código.

**Como aplicar**: o comentário diz a restrição, a armadilha ou a decisão que vale hoje. Não cite story, code-review nem correct-course: a história fica no git e no PR. Mudou o código, atualize ou apague o comentário no mesmo commit.

**Como verificar**: `spec/conventions/learning_spec.rb`.

### Documente débito conhecido no momento em que o cria

**Por quê**: atalho escondido é descoberto em produção.

**Como aplicar**: comentário inline com o que falta e o efeito hoje, mais a linha em [`DEBITOS.md`](../DEBITOS.md). Pago o débito, os dois saem no mesmo PR.

**Como verificar**: revisão do PR; todo atalho novo do diff tem as duas coisas.
