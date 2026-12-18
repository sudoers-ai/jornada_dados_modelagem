# j1: cada mes bate com a soma dos pedidos (a conta e feita na hora: o historico muda com o dia)
precisa_no_ar postgres_oltp
if [ "$(oltp "SELECT to_regclass('chamados.faturamento_mensal') IS NOT NULL")" != t ]; then
  falhou "a view chamados.faturamento_mensal não existe: recrie com make sql-oltp f=chamados/j1.sql"
else
  r=$(oltp "WITH certo AS (SELECT date_trunc('month', dt_venda)::date AS mes, count(*) AS pedidos, sum(valor_total) AS faturamento
                           FROM public.pedidos WHERE id IN (SELECT id_pedido FROM public.itens_pedidos) GROUP BY 1),
                 aluno AS (SELECT mes::date AS mes, pedidos::bigint AS pedidos, faturamento::numeric AS faturamento FROM chamados.faturamento_mensal)
            SELECT (SELECT count(*) FROM certo) || ' ' || (SELECT count(*) FROM aluno) || ' ' ||
                   (SELECT count(*) FROM certo c LEFT JOIN aluno a USING (mes) WHERE a.faturamento IS DISTINCT FROM c.faturamento) || ' ' ||
                   (SELECT count(*) FROM certo c LEFT JOIN aluno a USING (mes) WHERE a.pedidos IS DISTINCT FROM c.pedidos) || ' ' ||
                   (SELECT coalesce(sum(faturamento), 0) FROM aluno) || ' ' || (SELECT sum(faturamento) FROM certo)")
  set -- $r
  if [ $# -ne 6 ]; then
    falhou "não consegui ler a view: ela precisa ter as colunas mes, pedidos e faturamento"
  else
    meses=$1; linhas=$2; fat_errado=$3; ped_errado=$4; soma=$5; certo=$6
    [ "$linhas" = "$meses" ] && passou "uma linha por mês ($meses meses)" || falhou "a view tem $linhas linhas; são $meses meses"
    [ "$ped_errado" = 0 ] && passou "o número de pedidos de cada mês continua o mesmo" || falhou "$ped_errado mês(es) com o número de pedidos errado"
    if [ "$fat_errado" = 0 ]; then passou "o faturamento de cada mês bate com a controladoria (total: R$ $certo)"
    else falhou "$fat_errado mês(es) com o faturamento errado: a view soma R$ $soma, e a controladoria, R$ $certo"; fi
  fi
fi
