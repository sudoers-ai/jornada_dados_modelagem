**Dica 2: onde está.** O passo 09 (`etl/sql/09_fato_pedidos.sql`) calcula o preço unitário
com `i.valor_total / i.qtde`. No transacional: `SELECT * FROM itens_pedidos WHERE qtde <= 0;`
Um item com quantidade zero divide por zero, e o `MERGE` inteiro é desfeito: nenhum item entra,
nem os bons. E os passos depois do 09 nem rodam.
