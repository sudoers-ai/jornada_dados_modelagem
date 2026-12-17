-- Chamado p1: uma compra completa da cliente do chamado (pedido, itens, auditoria,
-- pagamento, historico de status, caminhao e carga), entregue no endereco principal
-- dela naquele momento. Funcao temporaria: some quando a sessao termina.
CREATE FUNCTION pg_temp.p1_pedido(p_quando timestamp, p_produtos integer[], p_qtdes integer[],
                                  p_uf char(2), p_geohash text)
RETURNS integer LANGUAGE plpgsql AS $$
DECLARE
    v_pessoa bigint; v_endereco integer; v_pedido integer; v_transporte integer;
    v_total numeric(10,2); v_peso integer; v_transportadora integer; v_custo numeric;
BEGIN
    SELECT id INTO v_pessoa FROM public.pessoas WHERE nome = 'Lívia Montenegro' AND dt_nasc = DATE '1993-05-21';
    SELECT id INTO v_endereco FROM public.enderecos WHERE id_pessoa = v_pessoa AND is_principal;
    SELECT sum(pr.valor_unit * q.qtde), sum(pr.peso_gramas * q.qtde) INTO v_total, v_peso
    FROM unnest(p_produtos, p_qtdes) AS q(id_produto, qtde) JOIN public.produtos pr ON pr.id = q.id_produto;

    INSERT INTO public.pedidos (id_pessoa, dt_venda, valor_total, id_endereco_entrega, status, created_at, updated_at)
    VALUES (v_pessoa, p_quando, v_total, v_endereco, 'entregue', p_quando, p_quando + interval '3 days')
    RETURNING id INTO v_pedido;

    INSERT INTO public.itens_pedidos (id_pedido, id_produto, qtde, valor_total, created_at, updated_at)
    SELECT v_pedido, q.id_produto, q.qtde, pr.valor_unit * q.qtde, p_quando, p_quando
    FROM unnest(p_produtos, p_qtdes) AS q(id_produto, qtde) JOIN public.produtos pr ON pr.id = q.id_produto;

    INSERT INTO public.auditoria_pedidos (id_pedido, dispositivo, geohash, telefone, device_id, uf, is_fraude,
                                          created_at, updated_at)
    VALUES (v_pedido, 'iPhone 14', p_geohash, '(19) 99812-4470', 'd-p1livia0', p_uf, false, p_quando, p_quando);

    INSERT INTO public.pagamentos (id_pedido, forma, parcelas, valor, status, dt_pagamento, created_at, updated_at)
    VALUES (v_pedido, 'pix', 1, v_total, 'aprovado', p_quando + interval '2 minutes', p_quando,
            p_quando + interval '2 minutes');

    INSERT INTO public.status_pedidos (id_pedido, status, dt_evento, created_at, updated_at)
    SELECT v_pedido, s.status, p_quando + s.depois, p_quando + s.depois, p_quando + s.depois
    FROM (VALUES ('criado', interval '0'), ('pago', interval '2 minutes'), ('separado', interval '5 hours'),
                 ('enviado', interval '1 day'), ('entregue', interval '3 days')) AS s(status, depois);

    SELECT id, custo_por_kg INTO v_transportadora, v_custo FROM public.transportadoras ORDER BY id LIMIT 1;
    INSERT INTO public.transportes (id_transportadora, placa, peso_total_gramas, valor_frete, dt_saida,
                                    dt_entrega_prevista, dt_entrega, created_at, updated_at)
    VALUES (v_transportadora, 'RLV4E21', v_peso, round(v_peso / 1000.0 * v_custo, 2), p_quando + interval '1 day',
            p_quando + interval '4 days', p_quando + interval '3 days', p_quando + interval '1 day', p_quando + interval '3 days')
    RETURNING id INTO v_transporte;
    INSERT INTO public.carga_pedidos (id_transporte, id_pedido, created_at, updated_at)
    VALUES (v_transporte, v_pedido, p_quando + interval '1 day', p_quando + interval '1 day');
    RETURN v_pedido;
END $$;
