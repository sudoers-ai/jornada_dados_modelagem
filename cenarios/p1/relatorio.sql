-- Chamado p1: o relatorio de vendas por cidade do Comercial, no DW
DROP VIEW IF EXISTS chamados.vendas_por_cidade;

CREATE VIEW chamados.vendas_por_cidade AS
SELECT date_trunc('month', f.dt_venda)::date AS mes,
       d.uf, d.cidade,
       count(DISTINCT f.id_pedido)           AS pedidos,
       sum(f.valor_total)                    AS faturamento
FROM public.fato_pedidos f
JOIN public.dim_pessoas d ON d.sk_pessoa = f.sk_pessoa
GROUP BY 1, 2, 3;
