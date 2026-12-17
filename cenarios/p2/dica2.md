**Dica 2: o que está errado.** O relatório lê a `fato_pedidos`, que tem uma linha por **item**,
guarda só o último pagamento de cada pedido e não sabe se o pagamento foi recusado. `cancelado`
mistura cartão recusado, boleto vencido e fraude barrada. E um pedido pode ter mais de uma tentativa:
agrupe `pagamentos` por `id_pedido` e veja. O DW não tem a informação no grão que a pergunta pede.
