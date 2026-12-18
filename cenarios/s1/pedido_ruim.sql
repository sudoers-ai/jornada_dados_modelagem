-- s1: um pedido do parceiro, igual a um pedido de verdade (a mesma cliente, o mesmo endereco,
-- o mesmo aparelho, pago por pix), mas com o item de quantidade ZERO. Devolve o id do pedido.
WITH molde AS (
    SELECT p.id, p.id_pessoa, p.id_endereco_entrega
    FROM public.pedidos p
    JOIN public.auditoria_pedidos a ON a.id_pedido = p.id
    WHERE a.device_id IS NOT NULL AND a.uf IN ('SP', 'MG', 'RJ') AND NOT a.is_fraude
      AND p.id_endereco_entrega IS NOT NULL
      AND EXISTS (SELECT 1 FROM public.pagamentos g WHERE g.id_pedido = p.id)
    ORDER BY p.id
    LIMIT 1),
produto AS (SELECT id, valor_unit FROM public.produtos ORDER BY id LIMIT 1),
novo AS (
    INSERT INTO public.pedidos (id_pessoa, dt_venda, valor_total, status, id_endereco_entrega)
    SELECT m.id_pessoa, localtimestamp - interval '2 hours', pr.valor_unit, 'pago', m.id_endereco_entrega
    FROM molde m, produto pr
    RETURNING id),
item AS (
    INSERT INTO public.itens_pedidos (id_pedido, id_produto, qtde, valor_total)
    SELECT novo.id, pr.id, 0, pr.valor_unit FROM novo, produto pr),
auditoria AS (
    INSERT INTO public.auditoria_pedidos (id_pedido, dispositivo, geohash, telefone, device_id, uf, is_fraude)
    SELECT novo.id, a.dispositivo, a.geohash, a.telefone, a.device_id, a.uf, false
    FROM novo, molde m JOIN public.auditoria_pedidos a ON a.id_pedido = m.id),
pagamento AS (
    INSERT INTO public.pagamentos (id_pedido, forma, parcelas, valor, status, dt_pagamento)
    SELECT novo.id, 'pix', 1, pr.valor_unit, 'aprovado', localtimestamp - interval '2 hours'
    FROM novo, produto pr),
situacao AS (
    INSERT INTO public.status_pedidos (id_pedido, status, dt_evento)
    SELECT novo.id, s, localtimestamp - interval '2 hours' FROM novo, (VALUES ('criado'), ('pago')) v(s))
SELECT id FROM novo;
