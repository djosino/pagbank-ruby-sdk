# Boas práticas de integração com o PagBank

Para quem consome a gem.

## Dinheiro e idempotência

- Gere a chave com as partes que definem a operação: assinante = assinatura local + cartão
  cifrado; assinatura = assinatura local + `CUST_`; cancelamento = `cancel` + `SUBS_`;
  estorno = `refund` + `PAYM_`.
- Depois de timeout ou 5xx numa escrita, não presuma falha: reconcilie pelo `reference_id`
  (webhook ou listagem). Se for repetir a mesma operação, use **a mesma chave**: chave nova
  para a mesma operação é cobrança em dobro. A doc de cancelamento e estorno dá 48 h de
  validade à chave: depois disso, reconcilie antes de repetir.
- Envie sempre um `reference_id` seu; é o que religa uma resposta perdida.
- Valores em centavos, inteiros. No banco, `decimal`, nunca `float`.

## Cartão (PCI)

- Cifre o cartão no navegador com o PagBank.js; PAN, validade e nome não passam pelo
  servidor.
- O CVV passa em memória: não persista, não logue, filtre em `filter_parameters`.
  Isso amplia o escopo além do SAQ A: avalie com quem cuida de conformidade.

## Webhooks

- Verifique a origem: `x-payload-signature` sobre o corpo cru (quando confirmado em
  Assinaturas) e/ou HTTP Basic na URL cadastrada.
- Grave o corpo cru antes de processar, com acesso restrito e retenção definida (tem dado
  pessoal).
- Processe de forma idempotente e tolerante a ordem: o mesmo evento pode repetir e um
  evento atrasado não pode reativar o que foi cancelado.
- Evento desconhecido se ignora, nunca confirma pagamento.
- Tenha uma rotina de reconciliação: webhook se perde.

## Decisões com listas

- Nunca importe, cancele ou marque órfão com lista parcial.
- Faça HTTP fora de lock de banco e recheque o estado depois.

## Operação

- Credenciais separadas por ambiente; falhe no boot de produção sem a URL de produção.
- Não deixe a interface do cliente esperando sem limite: timeouts curtos e mensagem.
- Teste no sandbox com os cartões de teste oficiais antes de cada release.
