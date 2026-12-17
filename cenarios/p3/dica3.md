**Dica 3: como resolver.** O `id_pedido` do rastreio é texto (veio assim da transportadora), e a
view compara `r.id_pedido::integer = p.id`. Um índice comum em `id_pedido` não serve para essa
comparação, porque ela converte a coluna antes de comparar. Há dois caminhos: um índice sobre a
mesma expressão que a view usa (um índice de expressão, com o `dt_evento` em seguida para já achar o
último evento), ou comparar no tipo da coluna, convertendo o lado do pedido, e indexar a coluna como
ela é. Confira com `EXPLAIN`: o certo mostra `Index Cond` com o `id_pedido`. Depois: `make conferir c=p3`.
