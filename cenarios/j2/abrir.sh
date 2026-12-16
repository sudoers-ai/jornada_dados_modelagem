# j2: tres clientes novos, sem pedido, e a view com INNER JOIN
precisa_no_ar postgres_oltp
historico_carregado || recusa "Este chamado vem depois da etapa 3: o transacional evoluído e o histórico de pedidos (make historico). Confira com: make conferir e=3"
ids=$(oltp "WITH base AS (SELECT max(id) AS m FROM public.pessoas)
            INSERT INTO public.pessoas (id, nome, sexo, dt_nasc)
            SELECT m + n, nome, sexo, nasc FROM base,
                   (VALUES (1, 'Helena Prado', 'F', DATE '1998-04-02'),
                           (2, 'Igor Tavares', 'M', DATE '1991-11-23'),
                           (3, 'Joana Freitas', 'F', DATE '2001-07-15')) v(n, nome, sexo, nasc)
            RETURNING id" | tr '\n' ' ')
[ -n "$ids" ] || recusa "Não consegui cadastrar os clientes novos."
echo "$ids" > "$ESTADO/j2.ids"
oltp "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
sql_oltp chamados/j2.sql >/dev/null || recusa "Não consegui criar a view chamados.clientes_compras."
