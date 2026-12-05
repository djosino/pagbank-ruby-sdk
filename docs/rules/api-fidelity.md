# Fidelidade à API

### Implemente só o que tem fonte

**Por quê**: campo inventado só falha com dinheiro de verdade.

**Como aplicar**: fontes aceitas: página oficial listada em [`../REFERENCIAS.md`](../REFERENCIAS.md) e comportamento observado registrado em [`../PENDENCIAS-PAGBANK.md`](../PENDENCIAS-PAGBANK.md). Cite a URL no código e no PR.

**Como verificar**: revisão do PR recusa campo sem referência; skill `/sync-spec`.

### O observado vale mais que a documentação

**Por quê**: a doc manda `x-idempotency-key`, o sandbox recusa; só `idempotency-key` funciona (2026-08-01).

**Como aplicar**: siga o observado, comente o motivo e registre a divergência na pendência.

**Como verificar**: `spec/conventions/protocol_spec.rb`.

### Na dúvida não validada por requisição, siga a documentação oficial

**Por quê**: decisão do mantenedor (2026-12-05), depois de a paginação de pagamentos da fatura ser presumida igual à das outras listagens sem teste.

**Como aplicar**: sobre requisição e retorno, o que foi validado por requisição prevalece; o resto segue a página oficial, tratada como verdadeira. Não estenda o observado em um endpoint a outro.

**Como verificar**: revisão do PR confere cada comportamento contra a página citada ou o registro em `docs/PENDENCIAS-PAGBANK.md`.

### Marque toda suposição como ASSUMPTION

**Por quê**: ambiguidade resolvida em silêncio vira bug que ninguém sabe que escolheu.

**Como aplicar**: `[ASSUMPTION <url>]` no código e linha em `docs/PENDENCIAS-PAGBANK.md`.

**Como verificar**: revisão do PR; a lista de pendências é testada no sandbox antes do release.
