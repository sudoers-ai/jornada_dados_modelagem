# p3: o rastreio intacto, a consulta lenta achando o pedido por um indice, em segundos,
# com o mesmo resultado (calculado na hora: o rastreio de quem esta na estrada muda com o dia)
precisa_no_ar postgres_oltp
ASSINATURA="SELECT count(*) || ' ' || sum(hashtext(id_pedido::text || '|' || dt_evento::text || '|' || evento)::bigint) FROM chamados.rastreamento"
if [ "$(oltp "SELECT to_regclass('chamados.rastreamento') IS NOT NULL AND to_regclass('chamados.painel_em_transito') IS NOT NULL")" != t ]; then
  falhou "a tabela chamados.rastreamento ou a view chamados.painel_em_transito sumiu: abra o chamado de novo (make cenario c=p3)"
else
  # 1) o rastreio continua com todas as linhas, sem mudanca
  agora=$(oltp "$ASSINATURA")
  if [ -n "$agora" ] && [ "$agora" = "$(cat "$ESTADO/p3.rastreio" 2>/dev/null)" ]; then
    passou "o rastreio continua com as ${agora%% *} linhas, sem mudança"
  else
    falhou "o rastreio mudou: apagar ou alterar eventos não vale (para voltar ao original: make cenario c=p3)"
  fi

  # 2) o painel le o rastreio de agora: continua uma view
  tipo=$(oltp "SELECT relkind FROM pg_class WHERE oid = 'chamados.painel_em_transito'::regclass")
  if [ "$tipo" != v ]; then
    falhou "chamados.painel_em_transito precisa continuar uma view: uma tabela ou view materializada mostra a foto de quando foi feita"
  else
    # 3) o plano: o rastreio de cada pedido achado por um indice (e nao lendo a tabela toda)
    plano=$(oltp "EXPLAIN SELECT * FROM chamados.painel_em_transito")
    if [ -z "$plano" ]; then
      falhou "não consegui rodar a view chamados.painel_em_transito"
    elif echo "$plano" | grep -q "Seq Scan on rastreamento"; then
      falhou "o painel ainda lê a tabela inteira de rastreio para cada pedido na estrada"
    elif ! echo "$plano" | grep -Eq "(Index Cond|Recheck Cond):.*id_pedido"; then
      falhou "o índice que o painel usa não acha o pedido: ele só percorre o rastreio em ordem e filtra linha a linha (hoje é rápido por sorte, porque quem está na estrada tem eventos recentes)"
    else
      passou "o painel acha o rastreio de cada pedido por um índice"
      # 4) o tempo: com o indice certo, milissegundos
      ms=$(oltp "EXPLAIN (ANALYZE, TIMING OFF) SELECT * FROM chamados.painel_em_transito" | sed -n 's/^Execution Time: \([0-9]*\).*/\1/p')
      if [ -n "$ms" ] && [ "$ms" -lt 2000 ]; then passou "o painel_em_transito abre em $ms ms"
      else falhou "o painel_em_transito ainda leva ${ms:-?} ms para abrir"; fi
      # 5) o mesmo resultado da consulta original, calculado na hora
      r=$(oltp "WITH certo AS (
                  SELECT DISTINCT ON (p.id) p.id::bigint AS id_pedido, p.dt_venda, e.cidade::text AS destino, e.uf::text AS uf,
                         r.evento::text AS ultimo_evento, r.dt_evento AS dt_ultimo_evento
                  FROM public.pedidos p
                  JOIN public.enderecos e ON e.id = p.id_endereco_entrega
                  LEFT JOIN chamados.rastreamento r ON r.id_pedido::text = p.id::text
                  WHERE p.status = 'enviado'
                  ORDER BY p.id, r.dt_evento DESC NULLS LAST, r.id DESC),
                aluno AS (SELECT id_pedido::bigint, dt_venda, destino::text, uf::text, ultimo_evento::text, dt_ultimo_evento
                          FROM chamados.painel_em_transito)
                SELECT (SELECT count(*) FROM certo) || ' ' || (SELECT count(*) FROM aluno) || ' ' ||
                       (SELECT count(*) FROM (SELECT * FROM certo EXCEPT ALL SELECT * FROM aluno) x) || ' ' ||
                       (SELECT count(*) FROM (SELECT * FROM aluno EXCEPT ALL SELECT * FROM certo) y)")
      set -- $r
      if [ $# -ne 4 ]; then
        falhou "não consegui comparar o painel: a view precisa manter as colunas id_pedido, dt_venda, destino, uf, ultimo_evento e dt_ultimo_evento"
      elif [ "$3" = 0 ] && [ "$4" = 0 ]; then
        passou "mostra o mesmo de antes: $1 pedidos na estrada, cada um com o último evento"
      else
        falhou "o resultado mudou: $(( $3 > $4 ? $3 : $4 )) dos $1 pedidos na estrada aparecem diferentes (ou faltando, ou sobrando)"
      fi
      # 6) um evento novo aparece na hora (testado numa transacao desfeita)
      novo=$(oltp_sessao <<SQL
BEGIN;
INSERT INTO chamados.rastreamento (id_pedido, id_transporte, dt_evento, evento, uf)
SELECT p.id, 0, now() + interval '1 hour', 'teste da conferência', 'SP'
FROM public.pedidos p WHERE p.status = 'enviado' ORDER BY p.id LIMIT 1;
SELECT count(*) FROM chamados.painel_em_transito WHERE ultimo_evento = 'teste da conferência';
ROLLBACK;
SQL
)
      [ "$novo" = 1 ] && passou "um evento novo aparece no painel na mesma hora (testei e desfiz)" \
        || falhou "um evento novo não apareceu no painel (testei numa transação desfeita): o painel precisa ler o rastreio de agora"
    fi
  fi

  # 7) as outras tres views do painel continuam iguais
  views=$(oltp "SELECT string_agg(c.relname || ':' || md5(pg_get_viewdef(c.oid)), ' ' ORDER BY c.relname)
                FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                WHERE n.nspname = 'chamados' AND c.relname IN ('painel_resumo_status', 'painel_atrasos', 'painel_ultimos_eventos')")
  [ -n "$views" ] && [ "$views" = "$(cat "$ESTADO/p3.views" 2>/dev/null)" ] && passou "as outras três views do painel continuam iguais" \
    || falhou "as outras views do painel (painel_resumo_status, painel_atrasos e painel_ultimos_eventos) mudaram: elas estavam certas"
fi
