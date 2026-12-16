**Dica 1: onde olhar.** Pegue um pedido com 3 itens e rode a consulta da view só para ele,
sem o `GROUP BY`: `SELECT p.id, p.valor_total, i.id_produto FROM pedidos p JOIN itens_pedidos i ON i.id_pedido = p.id WHERE p.id = 1;`
Quantas vezes o `valor_total` do pedido aparece?
