# p2: o cartao recusado agora pode ser tentado de novo (mais tentativas que pedidos),
# e o relatorio da recusa feito sobre a fato_pedidos
precisa_no_ar postgres_oltp postgres_dw
dw_carregado || recusa "Este chamado vem depois da etapa 7: o DW novo, carregado pelo ETL (make etl). Confira com: make conferir e=7"
[ -f "$ESTADO/p2.ids" ] && . cenarios/p2/desfazer.sh          # o que ficou de uma abertura anterior
# cada cartao recusado nos ultimos 90 dias foi tentado mais duas vezes, e recusado de novo
ids=$(oltp "INSERT INTO public.pagamentos (id_pedido, forma, parcelas, valor, status, dt_pagamento, created_at, updated_at)
            SELECT g.id_pedido, g.forma, g.parcelas, g.valor, 'recusado',
                   g.dt_pagamento + n * interval '1 minute', g.dt_pagamento + n * interval '1 minute' - interval '10 seconds',
                   g.dt_pagamento + n * interval '1 minute'
            FROM public.pagamentos g CROSS JOIN generate_series(1, 2) AS n
            WHERE g.status = 'recusado' AND g.forma IN ('cartao_credito', 'cartao_debito')
              AND g.created_at >= now() - interval '90 days' AND g.dt_pagamento IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM public.pagamentos o WHERE o.id_pedido = g.id_pedido AND o.id <> g.id)
            RETURNING id" | tr '\n' ' ')
[ -n "${ids// /}" ] || recusa "Não achei cartão recusado nos últimos 90 dias no seu transacional. Deixe o streaming rodar um pouco (make streaming-fundo) e abra de novo."
echo "$ids" > "$ESTADO/p2.ids"
echo -e "  ${C}Atualizando o DW com o mesmo ETL do make etl (leva alguns segundos)...${F}"
carga_dw || recusa "O ETL não rodou até o fim. Rode make etl, veja o erro e abra o chamado de novo."
dw "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
sql_dw cenarios/p2/consulta.sql >/dev/null || recusa "Não consegui criar a view chamados.recusa_por_forma."
