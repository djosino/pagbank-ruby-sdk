# Uso de IA

### Revise por uma pessoa todo código gerado

**Por quê**: o agente produz código plausível que pode contradizer a documentação.

**Como aplicar**: confira cada comportamento novo contra a fonte citada no PR; rode `just ci`.

**Como verificar**: checklist do template de PR; revisão pede a referência à fonte.

### Não coloque segredos nem dados pessoais no contexto

**Por quê**: prompts e logs de agente saem do repositório.

**Como aplicar**: `.claude/settings.json` nega leitura de `.env*`, `*.pem`, `*.key` e `credentials*`. Nunca cole credencial ou CPF real.

**Como verificar**: `spec/conventions/ai_config_spec.rb`.

### Meça a API real pelo runbook de homologação, com o mantenedor rodando o script

**Por quê**: na issue #55, cada sessão nova redescobria o fluxo: que o token está em
`PAGBANK_SANDBOX_TOKEN` e só no terminal do mantenedor, que `require 'base64'` falha no
Ruby dele, que as chaves de cartão e de webhook não cadastram a URL do Connect e qual opção
marcar no formulário de cadastro, que não tem opção Connect. Os scripts ficavam no
scratchpad da sessão e se perdiam.

**Como aplicar**: antes de medir, leia [`docs/HOMOLOGACAO.md`](../HOMOLOGACAO.md). Script
reaproveitável vai para `script/homologacao/` e é citado no runbook; o descartável pode
ficar fora do repositório. O agente escreve e lê a saída; o mantenedor roda. A saída traz
nomes, tipos, tamanhos, códigos e impressões digitais, nunca credencial. Passo novo de
cadastro, formulário ou armadilha entra no runbook no mesmo PR.

**Como verificar**: `spec/conventions/homologacao_spec.rb` (todo script de
`script/homologacao/` citado no runbook, sem `require 'base64'` e sem imprimir `ENV`); o
RuboCop inclui `script/**/*.rb`.

### Termine toda implementação perguntando por rule nova

**Por quê**: lição não registrada se repete.

**Como aplicar**: no fim, registre a rule em `docs/rules/` ou escreva "sem rule nova: motivo" na descrição do PR.

**Como verificar**: revisão do PR; formato conferido por `spec/conventions/docs_spec.rb`.
