# j2: todo cliente aparece, com os numeros certos, e zero para quem nao comprou
precisa_no_ar postgres_oltp
novos=$(cat "$ESTADO/j2.ids" 2>/dev/null | tr ' ' ',' | sed 's/,$//')
if [ "$(oltp "SELECT to_regclass('chamados.clientes_compras') IS NOT NULL")" != t ]; then
  falhou "a view chamados.clientes_compras não existe: recrie com make sql-oltp f=chamados/j2.sql"
else
  r=$(oltp "WITH certo AS (SELECT p.id, count(x.id) AS qtd, coalesce(sum(x.valor_total), 0) AS valor
                           FROM public.pessoas p LEFT JOIN public.pedidos x ON x.id_pessoa = p.id GROUP BY p.id),
                 aluno AS (SELECT id_pessoa::bigint AS id, qtd_pedidos::bigint AS qtd, valor_total::numeric AS valor FROM chamados.clientes_compras)
            SELECT (SELECT count(*) FROM certo) || ' ' || (SELECT count(*) FROM aluno) || ' ' || (SELECT count(DISTINCT id) FROM aluno) || ' ' ||
                   (SELECT count(*) FROM certo WHERE id NOT IN (SELECT id FROM aluno WHERE id IS NOT NULL)) || ' ' ||
                   (SELECT count(*) FROM certo c JOIN aluno a USING (id) WHERE a.qtd IS DISTINCT FROM c.qtd OR a.valor IS DISTINCT FROM c.valor) || ' ' ||
                   (SELECT count(*) FROM aluno WHERE id IN (${novos:-0}) AND (qtd IS DISTINCT FROM 0 OR valor IS DISTINCT FROM 0))")
  set -- $r
  if [ $# -ne 6 ]; then
    falhou "não consegui ler a view: ela precisa ter as colunas id_pessoa, qtd_pedidos e valor_total"
  else
    clientes=$1; linhas=$2; distintos=$3; faltam=$4; errados=$5; novos_sem_zero=$6
    [ "$faltam" = 0 ] && passou "todos os $clientes clientes aparecem, com ou sem pedido" || falhou "faltam $faltam dos $clientes clientes"
    [ "$linhas" = "$distintos" ] && passou "uma linha por cliente" || falhou "$linhas linhas para $distintos clientes: tem cliente repetido"
    [ "$novos_sem_zero" = 0 ] && [ "$faltam" = 0 ] && passou "os 3 clientes novos aparecem com 0 pedidos e R$ 0 (zero, não vazio)" \
      || { [ "$faltam" = 0 ] && falhou "os clientes novos precisam aparecer com 0 pedidos e valor 0, e não vazio"; }
    [ "$errados" = 0 ] && passou "o número de pedidos e o valor de cada cliente batem" || falhou "$errados cliente(s) com o número de pedidos ou o valor errado"
  fi
fi
