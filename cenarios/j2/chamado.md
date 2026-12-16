# Faltam clientes no relatório

**De:** Bruno, do Relacionamento

> Hoje entraram 3 clientes novos, e eles não aparecem no relatório de clientes, a view
> `chamados.clientes_compras`. Vou mandar a campanha de boas-vindas justamente para
> quem ainda não comprou! Preciso de **todos** os clientes, com quantos pedidos fizeram
> e quanto gastaram, com zero para quem ainda não comprou.

**Está resolvido quando:** todo cliente aparece uma vez, com o número de pedidos e o valor certos, e zero (não vazio) para quem não comprou.

## Como resolver

1. Veja o problema no transacional (`make psql-oltp`):
   `SELECT count(*) FROM chamados.clientes_compras; SELECT count(*) FROM pessoas;`
2. Corrija o `chamados/j2.sql` e salve.
3. Rode: `make sql-oltp f=chamados/j2.sql`
4. Confira: `make conferir c=j2`

Não mexa nos clientes nem nos pedidos: o problema está na consulta.
