-- Chamado p1 (parte 1): a Livia, cliente ha uns 7 meses, morando em Campinas,
-- e as cinco compras que ela fez la
BEGIN;
INSERT INTO public.pessoas (id, nome, sexo, dt_nasc, created_at, updated_at)
SELECT max(id) + 1, 'Lívia Montenegro', 'F', DATE '1993-05-21', now() - interval '220 days', now() - interval '220 days'
FROM public.pessoas;

INSERT INTO public.dispositivos (device_id, modelo, sistema, created_at, updated_at)
VALUES ('d-p1livia0', 'iPhone 14', 'iOS', now() - interval '220 days', now() - interval '220 days')
ON CONFLICT (device_id) DO NOTHING;

INSERT INTO public.enderecos (id_pessoa, logradouro, cidade, uf, cep, is_principal, created_at, updated_at)
SELECT id, 'Rua Barão de Jaguara, 1200', 'Campinas', 'SP', '13015-002', true,
       now() - interval '220 days', now() - interval '220 days'
FROM public.pessoas WHERE nome = 'Lívia Montenegro' AND dt_nasc = DATE '1993-05-21';

SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '170 days' + interval '10 hours 15 minutes', ARRAY[41, 90], ARRAY[1, 2], 'SP', '6gyf4bf');
SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '140 days' + interval '14 hours 40 minutes', ARRAY[188], ARRAY[2], 'SP', '6gyf4bf');
SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '110 days' + interval '20 hours 5 minutes', ARRAY[104, 133], ARRAY[1, 1], 'SP', '6gyf4bf');
SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '80 days' + interval '9 hours 30 minutes', ARRAY[58], ARRAY[1], 'SP', '6gyf4bf');
SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '55 days' + interval '19 hours 50 minutes', ARRAY[5, 90], ARRAY[1, 3], 'SP', '6gyf4bf');

COMMIT;
