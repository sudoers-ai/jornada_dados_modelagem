-- ==========================================================================
-- Chamado p3: o rastreio das entregas, como chega da integracao com as
-- transportadoras: um evento a cada 10 minutos, da coleta ate a entrega (ou
-- ate agora, para quem ainda esta na estrada). Sao uns 2 milhoes de linhas.
-- ==========================================================================
DROP TABLE IF EXISTS chamados.rastreamento CASCADE;

CREATE TABLE chamados.rastreamento (
    id             bigserial   PRIMARY KEY,
    id_pedido      varchar(20) NOT NULL,
    id_transporte  integer     NOT NULL,
    dt_evento      timestamp   NOT NULL,
    evento         varchar(40) NOT NULL,
    uf             char(2)
);

INSERT INTO chamados.rastreamento (id_pedido, id_transporte, dt_evento, evento, uf)
SELECT c.id_pedido::text, t.id, gs,
       CASE WHEN gs = t.dt_saida THEN 'coletado'
            WHEN t.dt_entrega IS NOT NULL AND gs > t.dt_entrega - interval '10 minutes' THEN 'entregue'
            ELSE 'em trânsito' END,
       e.uf
FROM public.carga_pedidos c
JOIN public.transportes t ON t.id = c.id_transporte
JOIN public.pedidos     p ON p.id = c.id_pedido
JOIN public.enderecos   e ON e.id = p.id_endereco_entrega
CROSS JOIN LATERAL generate_series(t.dt_saida, coalesce(t.dt_entrega, now()), interval '10 minutes') AS gs
ORDER BY t.dt_saida, gs;

ANALYZE chamados.rastreamento;
