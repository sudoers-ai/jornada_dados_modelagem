# s1: o ETL vai ate o fim com o item ruim na origem; o ruim fica na quarentena, uma vez so, e os
# bons entram todos. Um pedido ruim de teste (criado aqui e apagado no fim) prova que a regra vale
# para o proximo, e nao so para este. Nada aqui depende de data: tudo e lido na hora.
precisa_no_ar postgres_oltp postgres_dw
. cenarios/s1/apagar.sh
id=$(cat "$ESTADO/s1.pedido" 2>/dev/null)
qtde=$(oltp "SELECT qtde FROM public.itens_pedidos WHERE id_pedido = ${id:-0}")
if [ -z "$id" ] || [ -z "$qtde" ]; then
  falhou "o pedido do parceiro sumiu do transacional (o ambiente foi limpo ou refeito): abra o chamado de novo (make cenario c=s1)"
elif [ "$qtde" != 0 ]; then
  falhou "o item do pedido $id foi alterado no transacional (quantidade $qtde): a origem não é nossa, o conserto é no ETL"
else
  passou "o pedido $id do parceiro continua no transacional, como chegou"
  echo -e "  ${C}Criando um pedido ruim de teste e rodando o ETL duas vezes (leva alguns segundos)...${F}"
  teste=$(oltp_sessao < cenarios/s1/pedido_ruim.sql)
  parou=""
  for vez in 1 2; do
    for f in etl/sql/*.sql; do
      if ! erro=$(docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -v ON_ERROR_STOP=1 -U sudoers \
                    -d liga_sudoers_dw -f "/repo/$f" 2>&1 >/dev/null); then
        parou="$f ($(echo "$erro" | grep -m1 ERROR | sed 's/.*ERROR: *//'))"; break 2
      fi
    done
  done
  if [ -n "$parou" ]; then
    falhou "o ETL parou em $parou"
  elif [ "$(dw "SELECT count(*) FROM information_schema.columns WHERE table_schema = 'chamados'
                AND table_name = 'quarentena' AND column_name IN ('id_pedido', 'id_produto', 'motivo')")" != 3 ]; then
    passou "o ETL foi até o fim, duas vezes, com os pedidos ruins na origem"
    falhou "não achei a quarentena: a tabela chamados.quarentena do DW, com as colunas id_pedido, id_produto e motivo"
  else
    passou "o ETL foi até o fim, duas vezes, com os pedidos ruins na origem"
    r=$(dw "WITH ruins AS (SELECT id_pedido, id_produto FROM stg.itens_pedidos WHERE id_pedido IN ($id, ${teste:-0})),
                 q AS (SELECT id_pedido::bigint AS id_pedido, id_produto::bigint AS id_produto,
                              coalesce(trim(motivo::text), '') AS motivo FROM chamados.quarentena),
                 bons AS (SELECT i.* FROM stg.itens_pedidos i
                          WHERE i.qtde > 0
                            AND EXISTS (SELECT 1 FROM stg.auditoria_pedidos a WHERE a.id_pedido = i.id_pedido)
                            AND EXISTS (SELECT 1 FROM stg.pagamentos g WHERE g.id_pedido = i.id_pedido))
            SELECT (SELECT count(*) FROM ruins) || ' ' ||
                   (SELECT count(*) FROM ruins r WHERE EXISTS (SELECT 1 FROM q WHERE q.id_pedido = r.id_pedido
                                                               AND q.id_produto = r.id_produto AND q.motivo <> '')) || ' ' ||
                   (SELECT count(*) FROM ruins r WHERE (SELECT count(*) FROM q WHERE q.id_pedido = r.id_pedido
                                                        AND q.id_produto = r.id_produto) > 1) || ' ' ||
                   (SELECT count(*) FROM public.fato_pedidos WHERE id_pedido IN ($id, ${teste:-0})) || ' ' ||
                   (SELECT count(*) FROM q JOIN stg.itens_pedidos i ON i.id_pedido = q.id_pedido
                                                AND i.id_produto = q.id_produto WHERE i.qtde > 0) || ' ' ||
                   (SELECT count(*) FROM bons b WHERE NOT EXISTS (SELECT 1 FROM public.fato_pedidos f
                                                WHERE f.id_pedido = b.id_pedido AND f.id_produto = b.id_produto)) || ' ' ||
                   (SELECT count(*) FROM bons b JOIN public.fato_pedidos f ON f.id_pedido = b.id_pedido
                                                AND f.id_produto = b.id_produto
                     WHERE (f.qtde, f.valor_total) IS DISTINCT FROM (b.qtde, b.valor_total)) || ' ' ||
                   (SELECT count(*) FROM bons)")
    set -- $r
    if [ $# -ne 8 ]; then
      falhou "não consegui ler a quarentena e a fato_pedidos"
    else
      ruins=$1; na_q=$2; repetidos=$3; na_fato=$4; bons_na_q=$5; fora=$6; errados=$7; bons=$8
      if [ "$ruins" != 2 ]; then falhou "não achei os 2 itens ruins na staging: rode make etl"
      elif [ "$na_q" = 2 ]; then passou "o item do parceiro e o de teste estão na quarentena, com o motivo"
      else falhou "$((2 - na_q)) dos 2 itens ruins (o do parceiro e o de teste) não estão na quarentena com o motivo preenchido"; fi
      [ "$repetidos" = 0 ] && passou "rodar o ETL de novo não repete a linha na quarentena" \
        || falhou "o ETL rodou duas vezes, e a quarentena repetiu $repetidos item(ns): cada item ruim aparece uma vez só"
      [ "$na_fato" = 0 ] && passou "nenhum item ruim entrou na fato_pedidos" || falhou "$na_fato item(ns) ruim(ns) entraram na fato_pedidos"
      [ "$bons_na_q" = 0 ] || falhou "a quarentena segurou $bons_na_q item(ns) bom(ns), com quantidade maior que zero"
      if [ "$fora" = 0 ] && [ "$errados" = 0 ]; then passou "os $bons itens bons estão na fato_pedidos, com a quantidade e o valor da origem"
      else falhou "$fora item(ns) bom(ns) ficaram fora da fato_pedidos, e $errados com a quantidade ou o valor diferente da origem"; fi
    fi
  fi
  # o pedido de teste sai dos dois bancos, e a staging volta a ser a fotografia do transacional
  if [ -n "$teste" ]; then
    s1_apagar "$teste"
    for f in etl/sql/00_*.sql etl/sql/01_*.sql; do
      docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw \
        -f "/repo/$f" >/dev/null 2>&1 || break
    done
  fi
fi
