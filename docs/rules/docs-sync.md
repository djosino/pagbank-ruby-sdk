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
