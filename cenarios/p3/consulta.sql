-- ==========================================================================
-- Chamado p3: o painel da Logistica (Logistica)
--
-- O painel abre estas quatro views. Este arquivo recria as quatro: se mudar
-- alguma coisa AQUI, rode:
--     make sql-oltp f=chamados/p3.sql
-- Depois confira:
--     make conferir c=p3
-- O original fica em cenarios/p3/consulta.sql.
-- ==========================================================================

-- 1) pedidos dos ultimos 7 dias, por situacao
CREATE OR REPLACE VIEW chamados.painel_resumo_status AS
SELECT status, count(*) AS pedidos, sum(valor_total) AS valor
FROM public.pedidos
WHERE dt_venda >= now() - interval '7 days'
GROUP BY status;

-- 2) os pedidos na estrada e a ultima noticia de cada um
CREATE OR REPLACE VIEW chamados.painel_em_transito AS
SELECT p.id AS id_pedido, p.dt_venda, e.cidade AS destino, e.uf,
       u.evento AS ultimo_evento, u.dt_evento AS dt_ultimo_evento
FROM public.pedidos p
JOIN public.enderecos e ON e.id = p.id_endereco_entrega
LEFT JOIN LATERAL (
    SELECT r.evento, r.dt_evento
    FROM chamados.rastreamento r
    WHERE r.id_pedido::integer = p.id
    ORDER BY r.dt_evento DESC, r.id DESC
    LIMIT 1
) u ON true
WHERE p.status = 'enviado';

-- 3) caminhoes na estrada com o prazo vencido, por transportadora
CREATE OR REPLACE VIEW chamados.painel_atrasos AS
SELECT tr.nome AS transportadora, count(*) AS transportes_atrasados,
       min(t.dt_entrega_prevista) AS prazo_mais_antigo
FROM public.transportes t
JOIN public.transportadoras tr ON tr.id = t.id_transportadora
WHERE t.dt_entrega IS NULL AND t.dt_entrega_prevista < now()
GROUP BY tr.nome;

-- 4) os 20 eventos de rastreio mais recentes
CREATE OR REPLACE VIEW chamados.painel_ultimos_eventos AS
SELECT r.id, r.id_pedido, r.dt_evento, r.evento, r.uf
FROM chamados.rastreamento r
ORDER BY r.id DESC
LIMIT 20;
