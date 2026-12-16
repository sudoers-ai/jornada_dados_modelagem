-- ==========================================================================
-- Chamado j2: o relatorio de clientes (Relacionamento)
--
-- Este arquivo cria a view chamados.clientes_compras. Corrija AQUI e rode:
--     make sql-oltp f=chamados/j2.sql
-- Depois confira:
--     make conferir c=j2
-- O original fica em cenarios/j2/consulta.sql.
-- ==========================================================================
DROP VIEW IF EXISTS chamados.clientes_compras;

CREATE VIEW chamados.clientes_compras AS
SELECT p.id               AS id_pessoa,
       p.nome,
       count(x.id)        AS qtd_pedidos,
       sum(x.valor_total) AS valor_total
FROM public.pessoas p
JOIN public.pedidos x ON x.id_pessoa = p.id
GROUP BY p.id, p.nome
ORDER BY p.nome;
