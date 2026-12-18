-- ==========================================================================
-- Chamado s2: o relatorio de custo de frete (Logistica)
--
-- Este arquivo e a carga do relatorio, que roda toda noite depois do make etl.
-- Mude AQUI e rode:
--     make sql-dw f=chamados/s2.sql
-- Depois confira:
--     make conferir c=s2
-- O original fica em cenarios/s2/consulta.sql.
--
-- Sem BEGIN nem COMMIT: a carga da noite roda este arquivo dentro da
-- transacao dela.
-- ==========================================================================
DROP VIEW IF EXISTS chamados.custo_frete_mensal;

-- o que cada transportadora cobrou (frete_pago) e o que a tabela dela previa
-- para o peso levado (frete_previsto = peso em kg x custo por kg)
CREATE VIEW chamados.custo_frete_mensal AS
SELECT date_trunc('month', f.dt_saida)::date                  AS mes,
       t.nome                                                 AS transportadora,
       count(*)                                               AS entregas,
       round(sum(f.peso_gramas) / 1000.0, 1)                  AS peso_kg,
       sum(f.valor_frete)                                     AS frete_pago,
       round(sum(f.peso_gramas / 1000.0 * t.custo_por_kg), 2) AS frete_previsto
FROM public.fato_entregas f
JOIN public.dim_transportadora t ON t.sk_transportadora = f.sk_transportadora
GROUP BY 1, 2;
