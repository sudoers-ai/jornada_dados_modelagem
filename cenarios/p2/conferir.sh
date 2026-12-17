# p2: o relatorio com os numeros certos, lidos de uma fato de pagamentos no grao da tentativa,
# e o resto do DW intacto (a conta certa e feita na hora, a partir da staging do ultimo make etl)
precisa_no_ar postgres_dw
if [ "$(dw "SELECT to_regclass('stg.pagamentos') IS NOT NULL")" != t ]; then
  falhou "o DW não tem a staging (stg.pagamentos): rode make etl"
elif [ "$(dw "SELECT to_regclass('chamados.recusa_por_forma') IS NOT NULL")" != t ]; then
  falhou "a view chamados.recusa_por_forma não existe: recrie com make sql-dw f=chamados/p2.sql"
else
  # 1) os numeros do relatorio, forma a forma
  r=$(dw "WITH certo AS (SELECT fp.forma, fp.descricao, count(*) AS tentativas,
                                count(*) FILTER (WHERE g.status = 'recusado') AS recusadas,
                                round(100.0 * count(*) FILTER (WHERE g.status = 'recusado') / count(*), 1) AS taxa
                         FROM stg.pagamentos g JOIN public.dim_forma_pagamento fp ON fp.forma = g.forma
                         GROUP BY fp.forma, fp.descricao),
               aluno AS (SELECT forma::text AS forma, tentativas::bigint AS tentativas, recusadas::bigint AS recusadas,
                                round(taxa_recusa::numeric, 1) AS taxa
                         FROM chamados.recusa_por_forma)
          SELECT (SELECT count(*) FROM certo) || ' ' || (SELECT count(*) FROM aluno) || ' ' ||
                 (SELECT count(*) FROM certo c LEFT JOIN aluno a ON a.forma IN (c.forma, c.descricao)
                  WHERE (a.tentativas, a.recusadas, a.taxa) IS DISTINCT FROM (c.tentativas, c.recusadas, c.taxa)) || ' ' ||
                 (SELECT coalesce(sum(tentativas), 0) FROM aluno) || ' ' || (SELECT sum(tentativas) FROM certo) || ' ' ||
                 (SELECT coalesce(sum(recusadas), 0) FROM aluno) || ' ' || (SELECT sum(recusadas) FROM certo)")
  set -- $r
  if [ $# -ne 7 ]; then
    falhou "não consegui ler o relatório: a view precisa manter as colunas forma, tentativas, recusadas e taxa_recusa"
  else
    formas=$1; linhas=$2; erradas=$3
    if [ "$erradas" = 0 ] && [ "$linhas" = "$formas" ]; then
      passou "o relatório bate nas $formas formas: $5 tentativas, $7 recusadas"
    else
      falhou "$erradas das $formas formas com número errado no relatório: ele conta $4 tentativas e $6 recusadas, e houve $5 tentativas e $7 recusas"
    fi
  fi

  # 2) a fato de pagamentos: uma linha por tentativa, com a forma e o status certos
  if [ "$(dw "SELECT to_regclass('public.fato_pagamentos') IS NOT NULL")" != t ]; then
    falhou "o DW ainda não tem a fato_pagamentos"
  elif [ "$(dw "SELECT count(*) FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'fato_pagamentos'
                 AND column_name IN ('id_pagamento', 'sk_forma_pagamento', 'status')")" != 3 ]; then
    falhou "a fato_pagamentos precisa ter pelo menos as colunas id_pagamento, sk_forma_pagamento e status"
  else
    f=$(dw "SELECT (SELECT count(*) FROM public.fato_pagamentos) || ' ' || (SELECT count(DISTINCT id_pagamento) FROM public.fato_pagamentos) || ' ' ||
                   (SELECT count(*) FROM stg.pagamentos) || ' ' ||
                   (SELECT count(*) FROM stg.pagamentos g WHERE NOT EXISTS (SELECT 1 FROM public.fato_pagamentos x WHERE x.id_pagamento = g.id)) || ' ' ||
                   (SELECT count(*) FROM public.fato_pagamentos x JOIN stg.pagamentos g ON g.id = x.id_pagamento
                    LEFT JOIN public.dim_forma_pagamento fp ON fp.sk_forma_pagamento = x.sk_forma_pagamento
                    WHERE fp.forma IS DISTINCT FROM g.forma OR x.status::text IS DISTINCT FROM g.status)")
    set -- $f
    if [ $# -ne 5 ]; then
      falhou "não consegui ler a fato_pagamentos"
    else
      linhas=$1; distintos=$2; stg=$3; faltam=$4; erradas=$5
      [ "$linhas" = "$distintos" ] && passou "uma linha por tentativa de pagamento (o id_pagamento não se repete)" \
        || falhou "a fato_pagamentos tem $linhas linhas para $distintos pagamentos: tem tentativa repetida, e o grão está errado"
      if [ "$faltam" = 0 ] && [ "$distintos" = "$stg" ]; then passou "a fato tem as $stg tentativas da staging"
      else falhou "a fato tem $distintos tentativas, e a staging (a foto do último make etl) tem $stg ($faltam faltando): carregue de novo"; fi
      [ "$erradas" = 0 ] && passou "a forma e o status de cada tentativa batem com o transacional" \
        || falhou "$erradas tentativa(s) com a forma ou o status diferente do transacional"
    fi
  fi

  # 3) o relatorio le da fato (e nao da staging nem do transacional)
  usa=$(dw "WITH RECURSIVE dep(oid) AS (
              SELECT 'chamados.recusa_por_forma'::regclass::oid
              UNION
              SELECT d.refobjid FROM dep
              JOIN pg_rewrite r ON r.ev_class = dep.oid
              JOIN pg_depend d ON d.objid = r.oid AND d.classid = 'pg_rewrite'::regclass
                              AND d.refclassid = 'pg_class'::regclass AND d.refobjid <> dep.oid)
            SELECT string_agg(DISTINCT n.nspname || '.' || c.relname, ' ')
            FROM dep JOIN pg_class c ON c.oid = dep.oid JOIN pg_namespace n ON n.oid = c.relnamespace")
  if echo " $usa " | grep -Eq " (stg|oltp)\."; then
    falhou "o relatório lê a staging ou o transacional: no DW, ele precisa ler da fato_pagamentos"
  elif echo " $usa " | grep -q " public.fato_pagamentos "; then
    passou "o relatório lê da fato_pagamentos"
  else
    falhou "o relatório ainda não lê da fato_pagamentos"
  fi

  # 4) o resto do DW: o modelo igual ao DBML (o make etl continua rodando) e a fato_pedidos completa
  if ferramentas python data_simulator/verificador.py dw >/dev/null 2>&1; then
    passou "as tabelas do modelo continuam iguais ao DBML (o make etl continua rodando)"
  else
    falhou "o make conferir-dw acusa pendência: as tabelas que já existiam no DW não podem mudar (veja com make conferir-dw)"
  fi
  sem=$(dw "SELECT count(*) FROM stg.pedidos p
            WHERE EXISTS (SELECT 1 FROM stg.auditoria_pedidos a WHERE a.id_pedido = p.id)
              AND EXISTS (SELECT 1 FROM stg.pagamentos g WHERE g.id_pedido = p.id)
              AND EXISTS (SELECT 1 FROM stg.itens_pedidos i WHERE i.id_pedido = p.id)
              AND NOT EXISTS (SELECT 1 FROM public.fato_pedidos f WHERE f.id_pedido = p.id)")
  [ "$sem" = 0 ] && passou "a fato_pedidos continua com todos os pedidos" \
    || falhou "${sem:-?} pedido(s) da staging sumiram da fato_pedidos: rode make etl"
fi
