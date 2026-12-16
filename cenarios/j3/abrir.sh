# j3: um pedido com status inventado (com um item, para o faturamento continuar batendo)
precisa_no_ar postgres_oltp
historico_carregado || recusa "Este chamado vem depois da etapa 3: o transacional evoluído e o histórico de pedidos (make historico). Confira com: make conferir e=3"
[ "$(oltp "SELECT count(*) FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'pedidos' AND column_name = 'status'")" = 1 ] \
  || recusa "A tabela pedidos ainda não tem a coluna status (etapa 3). Confira com: make conferir e=3"
id=$(oltp "WITH novo AS (
              INSERT INTO public.pedidos (id_pessoa, dt_venda, valor_total, status)
              SELECT (SELECT min(id) FROM public.pessoas), now(), 189.90, 'banana'
              RETURNING id)
            INSERT INTO public.itens_pedidos (id_pedido, id_produto, qtde, valor_total)
            SELECT novo.id, (SELECT min(id) FROM public.produtos), 1, 189.90 FROM novo
            RETURNING id_pedido")
[ -n "$id" ] || recusa "O banco já recusa o status 'banana': parece que você já resolveu este chamado. Para abrir de novo, apague a sua regra (veja o nome com \\d pedidos no make psql-oltp e rode ALTER TABLE pedidos DROP CONSTRAINT <nome>)."
echo "$id" > "$ESTADO/j3.pedido"
