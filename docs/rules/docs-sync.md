# Documentação em dia

### Atualize no mesmo PR os documentos que a mudança afeta

**Por quê**: documento atrás do código responde errado com confiança, para pessoas e agentes.

**Como aplicar**:

| Mudou | Atualize |
|---|---|
| comportamento visível ao consumidor | `README.md` e `## [Unreleased]` do `CHANGELOG.md` |
| arquivo novo, movido ou removido em `lib/` | "Mapa do código" do `AGENTS.md` e `docs/ARCHITECTURE.md` |
| suposição ou divergência da API | `docs/PENDENCIAS-PAGBANK.md` |
| débito criado ou pago | `docs/DEBITOS.md` |
| comportamento ou interface pública | `docs/ESPECIFICACAO.md` |
| ordem ou escopo das entregas | `docs/WORKFLOWS.md` |
| consulta à documentação oficial | data e URL em `docs/REFERENCIAS.md` |

Se nada mudar para o consumidor, diga no PR: "documentação: sem mudança — motivo".

**Como verificar**: checklist do template de PR; `spec/conventions/docs_spec.rb` (links e caminhos do `AGENTS.md`).

### Descreva o contrato da gem, não uma aplicação que a usa

**Por quê**: a gem nasceu para uma aplicação e a documentação herdou comparações com ela ("o log atual", "na adoção pelo checkout", "confirmado pela aplicação"). A gem é multiaplicação: quem não conhece aquela aplicação não entende a frase, e o fato observado parece depender dela (issue #8).

**Como aplicar**: em `docs/`, nos `.md` da raiz e no template de PR, escreva o que a gem faz e o que quem a usa precisa fazer ("aplicação que usa a gem", "consumidor", "quem chama"). Fato observado leva ambiente e data, não a aplicação que o viu. Comparação com o comportamento de uma aplicação anterior não entra; se ela for a única fonte de um comportamento, registre o comportamento em `docs/PENDENCIAS-PAGBANK.md` antes de cortá-la. Planejamento de adoção fica no tracker da aplicação.

**Como verificar**: `spec/conventions/docs_spec.rb` ("consumer-neutral wording") recusa as formas usadas antes desta rule, inclusive dentro de blocos de código.
