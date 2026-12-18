-- ==========================================================================
-- Etapa 9: regras de validação em SQL  (consulta sugerida por uma IA)
--
-- Pedimos a uma IA uma consulta que criasse uma "folha de validação" dos
-- dados do transacional: uma view com quatro regras, cada uma dizendo o que
-- se ESPERA, o que foi ENCONTRADO e se a regra passou (ok).
--
-- A IA entregou o texto abaixo. UMA das quatro regras está com defeito: o
-- número de "encontrado" não bate com a realidade. O seu trabalho é REVISAR,
-- achar o erro e corrigir AQUI. Depois:
--     make sql-oltp f=validacao/regras.sql
-- E confira:
--     make conferir e=9
--
-- Quer voltar à sugestão original da IA? git checkout validacao/regras.sql
-- ==========================================================================
CREATE SCHEMA IF NOT EXISTS validacao;
DROP VIEW IF EXISTS validacao.regras;

CREATE VIEW validacao.regras AS
SELECT regra, esperado, encontrado, (encontrado = esperado) AS ok
FROM (
    -- Regra 1: todo pedido tem um pagamento ligado a ele.
    --          esperado = quantos pedidos existem; encontrado = quantos têm pagamento.
    SELECT 'todo pedido tem pagamento' AS regra,
           (SELECT count(*) FROM public.pedidos) AS esperado,
           (SELECT count(*) FROM public.pedidos p
             WHERE EXISTS (SELECT 1 FROM public.pagamentos g WHERE g.id_pedido = p.id)) AS encontrado

    UNION ALL
    -- Regra 2: todo pedido tem um endereço de entrega preenchido.
    SELECT 'todo pedido tem endereço de entrega',
           (SELECT count(*) FROM public.pedidos),
           (SELECT count(*) FROM public.pedidos WHERE id_endereco_entrega IS NOT NULL)

    UNION ALL
    -- Regra 3: o valor_total de cada pedido é a soma dos itens dele.
    --          esperado = 0 pedidos fora da regra; encontrado = quantos estão fora.
    SELECT 'o valor de cada pedido é a soma dos itens',
           0,
           (SELECT count(*) FROM public.pedidos p
             JOIN public.itens_pedidos i ON i.id_pedido = p.id
            WHERE abs(i.valor_total - p.valor_total) > 0.01)

    UNION ALL
    -- Regra 4: toda pessoa tem exatamente um endereço marcado como principal.
    SELECT 'toda pessoa tem exatamente um endereço principal',
           (SELECT count(*) FROM public.pessoas),
           (SELECT count(*) FROM public.pessoas p
             WHERE (SELECT count(*) FROM public.enderecos e
                     WHERE e.id_pessoa = p.id AND e.is_principal) = 1)
) t
ORDER BY regra;
