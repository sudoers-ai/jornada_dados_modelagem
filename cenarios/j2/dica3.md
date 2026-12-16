**Dica 3: como resolver.** Troque por `LEFT JOIN`: todo cliente fica, com o pedido ou com
nulos. O `count(x.id)` já dá 0; o `sum` dá vazio (`NULL`), então use `coalesce(sum(x.valor_total), 0)`.
Depois: `make sql-oltp f=chamados/j2.sql` e `make conferir c=j2`.
