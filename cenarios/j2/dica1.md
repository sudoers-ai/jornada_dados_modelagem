**Dica 1: onde olhar.** Compare o número de linhas da view com o de `pessoas`. Depois
procure os clientes que faltam: `SELECT * FROM pessoas WHERE id NOT IN (SELECT id_pessoa FROM chamados.clientes_compras);`
O que eles têm em comum?
