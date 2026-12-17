-- Chamado p1 (parte 2): ha 40 dias a Livia avisou que mudou para Recife, e o cadastro
-- registrou com a rotina de sempre. Depois disso, ela comprou mais tres vezes.
BEGIN;
SELECT chamados.mudar_endereco(id, 'Avenida Boa Viagem, 3500, ap. 801', 'Recife', 'PE', '51020-000')
FROM public.pessoas WHERE nome = 'Lívia Montenegro' AND dt_nasc = DATE '1993-05-21';

-- a mudanca foi ha 40 dias: sem os gatilhos, para o updated_at guardar essa data
SET session_replication_role = replica;
UPDATE public.enderecos
   SET updated_at = date_trunc('day', localtimestamp) - interval '40 days' + interval '11 hours 20 minutes'
 WHERE id_pessoa = (SELECT id FROM public.pessoas WHERE nome = 'Lívia Montenegro' AND dt_nasc = DATE '1993-05-21');
SET session_replication_role = DEFAULT;

SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '30 days' + interval '12 hours 10 minutes', ARRAY[77], ARRAY[1], 'PE', '7nxtg2c');
SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '18 days' + interval '21 hours 35 minutes', ARRAY[150, 188], ARRAY[1, 1], 'PE', '7nxtg2c');
SELECT pg_temp.p1_pedido(date_trunc('day', localtimestamp) - interval '7 days' + interval '8 hours 45 minutes', ARRAY[171], ARRAY[2], 'PE', '7nxtg2c');

COMMIT;
