# s3: a carga do aluno roda quatro vezes: a 1a poe a replica em dia; a 2a, seguida, nao traz nem
# grava nada; a 3a traz um pedido novo e um que mudou de situacao; a 4a traz a situacao desfeita.
# No fim a replica e igual ao transacional. O pedido de teste e a mudanca sao desfeitos no fim.
precisa_no_ar postgres_oltp postgres_dw
. cenarios/s3/ponte.sh
COLS="id, id_pessoa, dt_venda, valor_total, id_endereco_entrega, status, created_at, updated_at"
# roda a carga do aluno numa sessao que mede o que ela trouxe do transacional (as linhas que
# atravessaram a ponte, pelo plano de cada comando) e o que gravou na replica (as linhas com
# versao nova). Devolve "trazidas gravadas", ou nada se a carga deu erro.
rodar() {
  local saida
  saida=$( { printf '%s\n' "CREATE TEMP TABLE s3_antes AS SELECT id, xmin::text AS x FROM chamados.pedidos;" \
               "LOAD 'auto_explain';" "SET auto_explain.log_min_duration = 0;" "SET auto_explain.log_analyze = on;" \
               "SET auto_explain.log_nested_statements = on;" "SET auto_explain.log_level = warning;" '\o /dev/null'
             cat chamados/s3.sql
             printf '\n%s\n' '\o' "SET auto_explain.log_min_duration = -1;" \
               "SELECT 'S3GRAVADAS ' || ((SELECT count(*) FROM chamados.pedidos p LEFT JOIN s3_antes a ON a.id = p.id
                                          WHERE a.x IS DISTINCT FROM p.xmin::text)
                                       + (SELECT count(*) FROM s3_antes a WHERE NOT EXISTS
                                          (SELECT 1 FROM chamados.pedidos p WHERE p.id = a.id)));"
           } | docker exec -i modelagem_dw psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw 2>&1 )
  echo "$saida" | grep -q '^S3GRAVADAS ' || return 1
  echo "$(echo "$saida" | sed -n 's/.*Foreign Scan.*(actual[^)]*rows=\([0-9]*\) loops=\([0-9]*\)).*/\1 \2/p' \
          | awk '{ s += $1 * $2 } END { print s + 0 }') $(echo "$saida" | sed -n 's/^S3GRAVADAS //p')"
}
mudou_desde() { oltp "SELECT count(*) FROM public.pedidos WHERE updated_at >= '$1'"; }
if ! s3_ponte; then
  falhou "o DW não enxerga o transacional (o schema oltp do passo 00): rode make etl-passo p=00"
elif [ "$(dw "SELECT to_regclass('chamados.pedidos') IS NOT NULL")" != t ]; then
  falhou "a réplica chamados.pedidos não existe: rode make sql-dw f=chamados/s3.sql"
elif ! r1=$(rodar); then
  falhou "a carga deu erro: rode make sql-dw f=chamados/s3.sql e veja a mensagem"
else
  # a 2a carga, seguida: sem nada novo, nada atravessa e nada e gravado
  t1=$(oltp "SELECT localtimestamp")
  r2=$(rodar); set -- $r2
  trazidas=${1:-x}; gravadas=${2:-x}; mudaram=$(mudou_desde "$t1")
  if [ -z "$r2" ]; then falhou "a carga deu erro na segunda vez seguida"
  elif [ "$trazidas" -le $((mudaram + 10)) ] && [ "$gravadas" -le $((2 * mudaram)) ]; then
    passou "rodando duas vezes seguidas, a segunda trouxe $trazidas linha(s) do transacional e gravou $gravadas"
  else
    falhou "rodando duas vezes seguidas, a segunda trouxe $trazidas linha(s) do transacional e gravou $gravadas na réplica: sem nada novo, o certo é 0"
  fi
  # um pedido novo e um que muda de situacao (os dois desfeitos no fim)
  set -- $(oltp "SELECT id || ' ' || status FROM public.pedidos WHERE status = 'entregue' ORDER BY id DESC LIMIT 1")
  xid=${1:-0}; xstatus=${2:-}
  yid=$(oltp "INSERT INTO public.pedidos (id_pessoa, dt_venda, valor_total, status, id_endereco_entrega)
              SELECT id_pessoa, localtimestamp, 10.00, 'criado', id_endereco_entrega FROM public.pedidos WHERE id = $xid
              RETURNING id")
  oltp "UPDATE public.pedidos SET status = 'devolvido' WHERE id = $xid" >/dev/null
  t3=$(oltp "SELECT localtimestamp")
  r3=$(rodar)
  chegou=$(dw "SELECT (SELECT count(*) FROM chamados.pedidos WHERE id = ${yid:-0}) || ' ' ||
                      (SELECT count(*) FROM chamados.pedidos WHERE id = $xid AND status = 'devolvido')")
  # desfaz a mudanca e o pedido de teste, e roda a carga mais uma vez
  oltp "UPDATE public.pedidos SET status = '$xstatus' WHERE id = $xid" >/dev/null
  [ -z "$yid" ] || oltp "DELETE FROM public.pedidos WHERE id = $yid" >/dev/null
  [ -z "$yid" ] || dw "DELETE FROM chamados.pedidos WHERE id = $yid" >/dev/null
  t4=$(oltp "SELECT localtimestamp")
  r4=$(rodar)
  voltou=$(dw "SELECT count(*) FROM chamados.pedidos WHERE id = $xid AND status = '$xstatus'")
  set -- $chegou
  if [ -z "$yid" ] || [ "$xid" = 0 ]; then
    falhou "não consegui criar o pedido de teste no transacional"
  elif [ -z "$r3" ] || [ -z "$r4" ]; then
    falhou "a carga deu erro depois de um pedido novo e de uma mudança de situação"
  elif [ "$1" = 1 ] && [ "$2" = 1 ] && [ "$voltou" = 1 ]; then
    set -- $r3; mud=$(mudou_desde "$t3")
    if [ "$1" -le $((mud + 12)) ] && [ "$2" -le $((2 * mud + 4)) ]; then
      passou "um pedido novo e um que mudou de situação chegaram na carga seguinte, e só eles (testei e desfiz)"
    else
      falhou "o pedido novo e o que mudou chegaram, mas a carga trouxe $1 linha(s) e gravou $2: o certo é só os 2 que mudaram"
    fi
  elif [ "$1" != 1 ]; then
    falhou "um pedido novo no transacional não chegou à réplica na carga seguinte (testei e desfiz)"
  else
    falhou "um pedido que mudou de situação (o $xid, de $xstatus para devolvido) não chegou à réplica na carga seguinte (testei e desfiz)"
  fi
  # no fim, a replica e igual ao transacional (o que mudou depois que a ultima carga comecou nao conta)
  r=$(dw "WITH o AS (SELECT $COLS FROM oltp.pedidos),
               novos AS (SELECT id FROM o WHERE updated_at >= '$t4')
          SELECT (SELECT count(*) FROM (SELECT * FROM o EXCEPT SELECT $COLS FROM chamados.pedidos) a
                  WHERE a.id NOT IN (SELECT id FROM novos)) || ' ' ||
                 (SELECT count(*) FROM (SELECT $COLS FROM chamados.pedidos EXCEPT SELECT * FROM o) b
                  WHERE b.id NOT IN (SELECT id FROM novos)) || ' ' ||
                 (SELECT count(*) FROM chamados.pedidos)")
  set -- $r
  if [ $# -ne 3 ]; then falhou "não consegui comparar a réplica com o transacional: ela precisa ter as colunas da tabela pedidos"
  elif [ "$1$2" = 00 ]; then passou "a réplica é igual ao transacional ($3 pedidos)"
  else falhou "a réplica difere do transacional: $1 pedido(s) faltando ou desatualizados, $2 a mais ou diferentes"; fi
fi
