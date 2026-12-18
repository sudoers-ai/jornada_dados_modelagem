-- ==========================================================================
-- Chamado p2: a taxa de recusa por forma de pagamento (Controladoria)
--
-- Este arquivo cria a view chamados.recusa_por_forma, no DW. Corrija AQUI
-- (e crie o que faltar) e rode:
--     make sql-dw f=chamados/p2.sql
-- Depois confira:
--     make conferir c=p2
-- O original fica em cenarios/p2/consulta.sql.
-- ==========================================================================
DROP VIEW IF EXISTS chamados.recusa_por_forma;

CREATE VIEW chamados.recusa_por_forma AS
SELECT fp.descricao                                          AS forma,
       count(*)                                              AS tentativas,
       count(*) FILTER (WHERE f.status = 'cancelado')        AS recusadas,   -- pagamento recusado cancela o pedido
       round(100.0 * count(*) FILTER (WHERE f.status = 'cancelado') / count(*), 1) AS taxa_recusa
FROM public.fato_pedidos f
JOIN public.dim_forma_pagamento fp ON fp.sk_forma_pagamento = f.sk_forma_pagamento
GROUP BY fp.descricao
ORDER BY taxa_recusa DESC;
