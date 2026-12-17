# p3: o rastreio das entregas (uns 2 milhoes de linhas) e o painel da Logistica,
# com uma consulta que le o rastreio inteiro para cada pedido na estrada
precisa_no_ar postgres_oltp
historico_carregado || recusa "Este chamado vem depois da etapa 3: o transacional evoluído e o histórico de pedidos (make historico). Confira com: make conferir e=3"
[ "$(oltp "SELECT count(*) >= 10 FROM public.pedidos WHERE status = 'enviado'")" = t ] \
  || recusa "O painel mostra os pedidos na estrada (status enviado), e agora o seu transacional tem menos de 10. Deixe o streaming rodar um pouco (make streaming-fundo) e abra de novo."
echo -e "  ${C}Criando o rastreio das entregas (uns 2 milhões de linhas: pode levar meio minuto)...${F}"
oltp "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
sql_oltp cenarios/p3/rastreio.sql >/dev/null || recusa "Não consegui criar a tabela chamados.rastreamento."
sql_oltp cenarios/p3/consulta.sql >/dev/null || recusa "Não consegui criar as views chamados.painel_*."
# a assinatura do rastreio e das outras tres views, para a conferencia saber que nada mudou
oltp "SELECT count(*) || ' ' || sum(hashtext(id_pedido::text || '|' || dt_evento::text || '|' || evento)::bigint)
      FROM chamados.rastreamento" > "$ESTADO/p3.rastreio"
oltp "SELECT string_agg(c.relname || ':' || md5(pg_get_viewdef(c.oid)), ' ' ORDER BY c.relname)
      FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = 'chamados' AND c.relname IN ('painel_resumo_status', 'painel_atrasos', 'painel_ultimos_eventos')" > "$ESTADO/p3.views"
