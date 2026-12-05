# Aprendizado contínuo

### Registre a lição no mesmo PR que corrige o erro

**Por quê**: lição que fica só na conversa se perde na sessão seguinte e o erro volta.

**Como aplicar**: correção do dono, achado de revisão, bug, CI quebrado ou divergência da fonte viram rule em `docs/rules/`. Divergência ou suposição sobre a API vai também para [`PENDENCIAS-PAGBANK.md`](../PENDENCIAS-PAGBANK.md).

**Como verificar**: PR de `fix` traz rule ou "sem rule nova: motivo"; checklist do template de PR.

### Transforme em spec a rule que puder ser verificada

**Por quê**: rule que depende de memória é esquecida; spec falha sozinha.

**Como aplicar**: escreva a spec em `spec/conventions/` (ou a spec do comportamento) e cite-a em "Como verificar". Se não der, diga qual é a checagem manual. Rule não substitui teste.

**Como verificar**: revisão do PR recusa "Como verificar" que cite arquivo inexistente sem registro em [`DEBITOS.md`](../DEBITOS.md).

### Mantenha as rules curtas, atuais e indexadas

**Por quê**: rule duplicada, velha ou fora do índice não é lida e contradiz as outras.

**Como aplicar**: atualize o arquivo da área em vez de criar outro; corrija ou apague a rule errada; arquivo novo entra na tabela do `AGENTS.md`.

**Como verificar**: `spec/conventions/learning_spec.rb` (índice) e `spec/conventions/docs_spec.rb` (formato).
