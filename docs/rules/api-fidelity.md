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

### Fixe host de ambiente só com página oficial e decisão registrada

**Por quê**: `ambientes-disponiveis` não lista Assinaturas; o host de produção
(`api.assinaturas.pagseguro.com`) vem só da página de criptografia (P-1). Trocar por
`api.pagseguro.com` "porque é o host geral" mandaria toda chamada de produção para outra API.
O mesmo vale para o Connect (P-11), cujas páginas divergem.

**Como aplicar**: host novo ou trocado em `SUBSCRIPTION_HOSTS` ou `Connect::HOSTS` só com a
URL da página no comentário e a decisão do mantenedor, datada, na pendência; sem isso, o
ambiente não existe e o consumidor passa `base_url`. Nunca chame produção para confirmar.

**Como verificar**: `spec/conventions/protocol_spec.rb` exige cada host fixado citado em
`docs/PENDENCIAS-PAGBANK.md`.

### Tire o caminho de cada campo do schema daquele objeto

**Por quê**: o pagamento da fatura não tem `amount` no topo, como fatura e estorno: o valor vem em `invoice.amount.value`. Presumir a mesma forma faria o valor chegar `nil`.

**Como aplicar**: antes de criar um leitor, abra a página que devolve o objeto; sem schema, marque `[ASSUMPTION]`.

**Como verificar**: `spec/pagbank_sdk/record_spec.rb`.

### Devolva nil no campo de resposta que se sabe errado, não o repasse

**Por quê**: com `reference_id`, o `result_set.total` de `GET /customers` conta todos os
assinantes (D-8), e `search_by_reference_id` o entregava como quantidade de achados. Um
número plausível e errado engana mais que `nil`, e só o comentário e o README avisavam.

**Como aplicar**: divergência registrada em `docs/PENDENCIAS-PAGBANK.md` que torna um campo
falso naquele endpoint ou filtro vira `nil` no valor devolvido, com comentário citando a
divergência e entrada em "Alterado" do `CHANGELOG.md`. Não estenda o erro a outro filtro sem
observação: confirme antes (como o `total` com `q`, P-23).

**Como verificar**: `spec/pagbank_sdk/resources/customers_spec.rb` ("returns no total, as
result_set.total ignores the filter"); no resto, revisão do PR confere cada divergência de
campo em `PENDENCIAS-PAGBANK.md` contra o valor devolvido.

### Marque toda suposição como ASSUMPTION

**Por quê**: ambiguidade resolvida em silêncio vira bug que ninguém sabe que escolheu.

**Como aplicar**: `[ASSUMPTION <url>]` no código e linha em `docs/PENDENCIAS-PAGBANK.md`.

**Como verificar**: revisão do PR; a lista de pendências é testada no sandbox antes do release.
