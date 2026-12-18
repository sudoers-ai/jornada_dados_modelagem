# O faturamento não bate com o da controladoria

**De:** Rafaela, da Controladoria

> O relatório de faturamento mensal, a view `chamados.faturamento_mensal`, dá mais de
> três vezes o que nós fechamos. A controladoria soma o `valor_total` de cada pedido do
> mês, uma vez só. Quem está certo?

**Está resolvido quando:** o faturamento de cada mês bate com a soma dos pedidos do mês, e o número de pedidos continua o mesmo.

## Como resolver

1. Veja o problema no transacional (`make psql-oltp`):
   `SELECT * FROM chamados.faturamento_mensal;`
2. Corrija o `chamados/j1.sql` e salve.
3. Rode: `make sql-oltp f=chamados/j1.sql`
4. Confira: `make conferir c=j1`

Não mexa nos pedidos: o problema está na consulta.

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [Modelagem Dimensional  Contexto e Evolução dos Dados](https://www.youtube.com/shorts/Pa35qsl8qfw) — corte rápido
<!-- videos:fim -->
