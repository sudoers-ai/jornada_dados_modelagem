**Dica 2: o que está errado.** A lenta é a `painel_em_transito`. Para cada pedido na estrada,
ela procura o último evento na `chamados.rastreamento`, que tem uns 2 milhões de linhas e um
índice só, o da chave primária (`id`). O plano mostra `Seq Scan on rastreamento`: a tabela inteira,
uma vez para cada pedido. Falta um índice que ache o pedido. Mas olhe com calma o tipo da coluna
`id_pedido` (`\d chamados.rastreamento`) e como a view compara.
