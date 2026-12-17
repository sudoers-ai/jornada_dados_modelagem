**Dica 1: onde olhar.** Compare o total de `tentativas` do relatório com o número de pagamentos
do transacional (`SELECT count(*) FROM pagamentos;` no `make psql-oltp`). Depois veja que status um
pagamento pode ter e por quais motivos um pedido acaba `cancelado`. É a mesma coisa?
