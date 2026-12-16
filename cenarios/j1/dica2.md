**Dica 2: o que está errado.** O `JOIN` com `itens_pedidos` repete o pedido uma vez por item.
O `valor_total` é do pedido inteiro, então o `sum` soma o mesmo valor 2, 3, 4 vezes. É o erro de
grão mais comum: juntar uma tabela "mais fina" e somar uma coluna da "mais grossa".
