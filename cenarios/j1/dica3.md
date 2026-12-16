**Dica 3: como resolver.** Some no grão certo: ou some `i.valor_total` (o valor de cada item),
ou tire o `JOIN` e some `p.valor_total` direto da `pedidos`. Depois: `make sql-oltp f=chamados/j1.sql`
e `make conferir c=j1`.
