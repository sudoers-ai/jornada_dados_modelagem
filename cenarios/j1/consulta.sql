-- ==========================================================================
-- Chamado j1: o faturamento mensal (Controladoria)
--
-- Este arquivo cria a view chamados.faturamento_mensal. Corrija AQUI e rode:
--     make sql-oltp f=chamados/j1.sql
-- Depois confira:
--     make conferir c=j1
-- O original fica em cenarios/j1/consulta.sql.
-- ==========================================================================
DROP VIEW IF EXISTS chamados.faturamento_mensal;

CREATE VIEW chamados.faturamento_mensal AS
SELECT date_trunc('month', p.dt_venda)::date AS mes,
       count(DISTINCT p.id)                  AS pedidos,
       sum(p.valor_total)                    AS faturamento
FROM public.pedidos p
JOIN public.itens_pedidos i ON i.id_pedido = p.id     -- so pedidos com item
GROUP BY 1
ORDER BY 1;
