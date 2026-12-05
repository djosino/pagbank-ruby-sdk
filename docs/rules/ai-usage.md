# Uso de IA

### Revise por uma pessoa todo código gerado

**Por quê**: o agente produz código plausível que pode contradizer a documentação.

**Como aplicar**: confira cada comportamento novo contra a fonte citada no PR; rode `just ci`.

**Como verificar**: checklist do template de PR; revisão pede a referência à fonte.

### Não coloque segredos nem dados pessoais no contexto

**Por quê**: prompts e logs de agente saem do repositório.

**Como aplicar**: `.claude/settings.json` nega leitura de `.env*`, `*.pem`, `*.key` e `credentials*`. Nunca cole credencial ou CPF real.

**Como verificar**: `spec/conventions/ai_config_spec.rb`.

### Termine toda implementação perguntando por rule nova

**Por quê**: lição não registrada se repete.

**Como aplicar**: no fim, registre a rule em `docs/rules/` ou escreva "sem rule nova: motivo" na descrição do PR.

**Como verificar**: revisão do PR; formato conferido por `spec/conventions/docs_spec.rb`.
