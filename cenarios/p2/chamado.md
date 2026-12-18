# Qual forma de pagamento mais recusa?

**De:** Rafaela, da Controladoria

> Vamos renegociar as taxas com o banco e com a operadora de cartão, e preciso saber, por
> forma de pagamento, quantas tentativas de pagamento fizemos, quantas foram recusadas e a
> taxa de recusa. O relatório que temos, a view `chamados.recusa_por_forma` no DW, diz que o
> boleto é o campeão de recusa, mas a operadora diz que os números dela não batem com os
> nossos. Recusa é quando o banco ou a operadora diz não a uma tentativa. Boleto que venceu
> sem ser pago não é recusa: é desistência.

**Está resolvido quando:** o DW tem uma fato de pagamentos, a `fato_pagamentos`, com uma linha por tentativa, e o relatório lê dela, com os números certos de cada forma.

## Como resolver

1. Veja o relatório no DW (`make psql-dw`): `SELECT * FROM chamados.recusa_por_forma;`
2. Ele está em `chamados/p2.sql`. Descubra de onde vêm os números, e por que não batem.
3. Crie a fato no DW, carregue a partir da staging (`stg`, a foto do último `make etl`) e refaça
   o relatório sobre ela, com as mesmas colunas (a taxa em %, com uma casa).
   Rode com `make sql-dw f=chamados/p2.sql`.
4. Confira: `make conferir c=p2`

A fato precisa ter pelo menos `id_pagamento` (o id do pagamento no transacional),
`sk_forma_pagamento` e `status`. O resto do desenho é seu. Não mude as tabelas que já existem
no DW: o `make etl` precisa continuar rodando.
