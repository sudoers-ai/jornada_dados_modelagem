# p1: duas versoes da Livia, cada compra na versao do dia em que foi feita (nas tres fatos),
# o transacional com os dois enderecos, a rotina que nao apaga a historia e o resto do DW fechando.
# As datas mudam com o dia em que o chamado foi aberto: tudo e calculado na hora.
precisa_no_ar postgres_oltp postgres_dw
p=$(cat "$ESTADO/p1.pessoa" 2>/dev/null)
mud=$(cat "$ESTADO/p1.mudanca" 2>/dev/null)
DEVERIA="CASE WHEN x.dt_venda < '$mud' THEN 'Campinas' ELSE 'Recife' END"
if [ -z "$p" ] || [ -z "$mud" ] || [ "$(oltp "SELECT count(*) FROM public.pessoas WHERE id = $p")" != 1 ] \
   || [ "$(dw "SELECT count(*) > 0 FROM public.dim_pessoas WHERE id = $p")" != t ]; then
  falhou "a Lívia não está mais nos dois bancos (o ambiente foi limpo ou refeito): abra o chamado de novo (make cenario c=p1)"
elif [ "$(dw "SELECT 'public.dim_pessoas'::regclass::oid || ' ' || 'public.fato_pedidos'::regclass::oid")" != "$(cat "$ESTADO/p1.dw" 2>/dev/null)" ]; then
  falhou "o DW foi refeito do zero, e o chamado pede o conserto com ele no ar. Abra de novo: make cenario c=p1"
else
  # 1) a dimensao: Campinas ate a mudanca, Recife depois
  r=$(dw "WITH v AS (SELECT row_number() OVER (ORDER BY dt_inicio, sk_pessoa) AS n, d.* FROM public.dim_pessoas d WHERE d.id = $p),
               x AS (SELECT dt_venda FROM stg.pedidos WHERE id_pessoa = $p)
          SELECT (SELECT count(*) FROM v) || ' ' || coalesce((
                   SELECT (v1.cidade = 'Campinas' AND v1.uf = 'SP' AND NOT v1.is_atual AND v1.dt_fim = v2.dt_inicio
                           AND v2.cidade = 'Recife' AND v2.uf = 'PE' AND v2.is_atual AND v2.dt_fim IS NULL
                           AND v1.dt_inicio <= (SELECT min(dt_venda) FROM x)
                           AND v2.dt_inicio >  (SELECT max(dt_venda) FROM x WHERE dt_venda <  '$mud')
                           AND v2.dt_inicio <= (SELECT min(dt_venda) FROM x WHERE dt_venda >= '$mud'))::text
                   FROM v v1 JOIN v v2 ON v1.n = 1 AND v2.n = 2), 'f')")
  set -- $r
  if [ "${1:-0}" != 2 ]; then
    falhou "a Lívia tem ${1:-0} versão(ões) na dim_pessoas, e a história dela pede 2: Campinas até a mudança, Recife depois"
  elif [ "$2" != true ]; then
    falhou "as 2 versões da Lívia não contam a história certa: Campinas (SP) até a mudança, fechada quando a de Recife (PE) começa, e Recife como a atual"
  else
    passou "a Lívia tem 2 versões na dim_pessoas: Campinas até a mudança, Recife depois"
  fi

  # 2) as fatos: cada compra aponta para a versao do dia em que foi feita
  r=$(dw "WITH x AS (SELECT id, dt_venda FROM stg.pedidos WHERE id_pessoa = $p),
               certo AS (SELECT x.id, d.sk_pessoa FROM x JOIN public.dim_pessoas d ON d.id = $p
                         AND x.dt_venda >= d.dt_inicio AND x.dt_venda < coalesce(d.dt_fim, 'infinity')
                         AND d.cidade = $DEVERIA)
          SELECT (SELECT count(*) FROM x) || ' ' ||
                 (SELECT count(*) FROM x WHERE NOT EXISTS (SELECT 1 FROM public.fato_pedidos f WHERE f.id_pedido = x.id)) || ' ' ||
                 (SELECT count(*) FROM public.fato_pedidos f JOIN x ON x.id = f.id_pedido
                  WHERE f.sk_pessoa IS DISTINCT FROM (SELECT sk_pessoa FROM certo WHERE certo.id = x.id)) || ' ' ||
                 (SELECT count(*) FROM public.fato_ciclo_pedido f JOIN x ON x.id = f.id_pedido
                  WHERE f.sk_pessoa IS DISTINCT FROM (SELECT sk_pessoa FROM certo WHERE certo.id = x.id)) || ' ' ||
                 (SELECT count(*) FROM public.fato_entregas f JOIN x ON x.id = f.id_pedido
                  WHERE f.sk_pessoa IS DISTINCT FROM (SELECT sk_pessoa FROM certo WHERE certo.id = x.id))")
  set -- $r
  if [ $# -ne 5 ]; then
    falhou "não consegui ler as fatos da Lívia"
  elif [ "$2" != 0 ]; then
    falhou "$2 das $1 compras da Lívia sumiram da fato_pedidos: rode make etl"
  elif [ "$3$4$5" = 000 ]; then
    passou "as $1 compras da Lívia apontam para a versão do dia em que foram feitas, nas três fatos"
  else
    falhou "compras da Lívia na versão errada: $3 linha(s) na fato_pedidos, $4 na fato_ciclo_pedido e $5 na fato_entregas"
  fi

  # 3) o transacional: o endereco antigo guardado, o novo como principal, e cada pedido onde foi entregue
  r=$(oltp "WITH e AS (SELECT * FROM public.enderecos WHERE id_pessoa = $p),
                 x AS (SELECT p.id, p.dt_venda, y.cidade FROM public.pedidos p
                       LEFT JOIN public.enderecos y ON y.id = p.id_endereco_entrega WHERE p.id_pessoa = $p)
            SELECT (SELECT count(*) FROM e WHERE is_principal) || ' ' ||
                   (SELECT count(*) FROM e WHERE is_principal AND cidade = 'Recife' AND uf = 'PE') || ' ' ||
                   (SELECT count(*) FROM e WHERE NOT is_principal AND cidade = 'Campinas' AND uf = 'SP') || ' ' ||
                   (SELECT count(*) FROM x WHERE cidade IS DISTINCT FROM $DEVERIA) || ' ' || (SELECT count(*) FROM x)")
  set -- $r
  if [ "${1:-}" = 1 ] && [ "${2:-}" = 1 ] && [ "${3:-0}" -ge 1 ]; then
    passou "no transacional, a Lívia tem o endereço antigo (Campinas) guardado e o de Recife como principal"
  else
    falhou "no transacional, a Lívia precisa ter os dois endereços: o de Campinas guardado (não principal) e o de Recife como o principal"
  fi
  [ "${4:-x}" = 0 ] && passou "cada pedido dela aponta para o endereço onde foi entregue" \
    || falhou "${4:-?} dos ${5:-?} pedidos dela apontam para o endereço errado: o que foi entregue em Campinas tem que continuar apontando para Campinas"

  # 4) a rotina do cadastro: uma mudanca feita agora (e desfeita no fim) guarda o endereco anterior
  t=$(oltp_sessao <<SQL
BEGIN;
CREATE TEMP TABLE p1_antes ON COMMIT DROP AS SELECT id, logradouro, cidade, uf, cep FROM public.enderecos WHERE id_pessoa = $p;
\o /dev/null
SELECT chamados.mudar_endereco($p, 'Rua da Conferência, 1', 'Cidade da Conferência', 'SP', '01000-000');
\o
SELECT (SELECT count(*) FROM public.enderecos WHERE id_pessoa = $p) - (SELECT count(*) FROM p1_antes) || ' ' ||
       (SELECT count(*) FROM public.enderecos WHERE id_pessoa = $p AND is_principal) || ' ' ||
       (SELECT count(*) FROM public.enderecos WHERE id_pessoa = $p AND is_principal AND cidade = 'Cidade da Conferência') || ' ' ||
       (SELECT count(*) FROM p1_antes a JOIN public.enderecos e USING (id)
        WHERE (e.logradouro, e.cidade, e.uf, e.cep) IS NOT DISTINCT FROM (a.logradouro, a.cidade, a.uf, a.cep)) || ' ' ||
       (SELECT count(*) FROM p1_antes);
ROLLBACK;
SQL
)
  set -- $t
  if [ $# -ne 5 ]; then
    falhou "não consegui testar uma mudança nova: o cadastro chama chamados.mudar_endereco(id da pessoa, logradouro, cidade, uf, cep)"
  elif [ "$1" = 1 ] && [ "$2" = 1 ] && [ "$3" = 1 ] && [ "$4" = "$5" ]; then
    passou "uma mudança de endereço nova guarda o endereço anterior (testei pela rotina do cadastro e desfiz)"
  else
    falhou "se outro cliente se mudar hoje, a história dele se perde também (testei uma mudança pela rotina do cadastro e desfiz)"
  fi

  # 5) o resto do DW: uma versao por endereco, uma atual por pessoa, ninguem mais na versao errada, nada sumiu
  r=$(dw "SELECT (SELECT count(*) FROM stg.enderecos e WHERE NOT EXISTS (SELECT 1 FROM public.dim_pessoas d WHERE d.id_endereco = e.id))
               + (SELECT count(*) FROM public.dim_pessoas d WHERE NOT EXISTS (SELECT 1 FROM stg.enderecos e WHERE e.id = d.id_endereco))
               + (SELECT count(*) - count(DISTINCT id_endereco) FROM public.dim_pessoas)
               + (SELECT count(*) FROM (SELECT id FROM public.dim_pessoas GROUP BY id HAVING count(*) FILTER (WHERE is_atual) <> 1) a)
               + (SELECT count(*) FROM public.dim_pessoas a JOIN public.dim_pessoas b ON a.id = b.id AND a.sk_pessoa < b.sk_pessoa
                  AND a.dt_inicio < coalesce(b.dt_fim, 'infinity') AND b.dt_inicio < coalesce(a.dt_fim, 'infinity')) || ' ' ||
                 ((SELECT count(*) FROM public.fato_pedidos f JOIN stg.pedidos x ON x.id = f.id_pedido
                   JOIN public.dim_pessoas d ON d.sk_pessoa = f.sk_pessoa
                   WHERE x.id_pessoa <> $p AND (d.id <> x.id_pessoa OR NOT (x.dt_venda >= d.dt_inicio AND x.dt_venda < coalesce(d.dt_fim, 'infinity'))))
                + (SELECT count(*) FROM public.fato_ciclo_pedido f JOIN stg.pedidos x ON x.id = f.id_pedido
                   JOIN public.dim_pessoas d ON d.sk_pessoa = f.sk_pessoa
                   WHERE x.id_pessoa <> $p AND (d.id <> x.id_pessoa OR NOT (x.dt_venda >= d.dt_inicio AND x.dt_venda < coalesce(d.dt_fim, 'infinity'))))
                + (SELECT count(*) FROM public.fato_entregas f JOIN stg.pedidos x ON x.id = f.id_pedido
                   JOIN public.dim_pessoas d ON d.sk_pessoa = f.sk_pessoa
                   WHERE x.id_pessoa <> $p AND (d.id <> x.id_pessoa OR NOT (x.dt_venda >= d.dt_inicio AND x.dt_venda < coalesce(d.dt_fim, 'infinity'))))) || ' ' ||
                 ((SELECT count(*) FROM stg.pedidos x
                   WHERE EXISTS (SELECT 1 FROM stg.auditoria_pedidos a WHERE a.id_pedido = x.id)
                     AND EXISTS (SELECT 1 FROM stg.pagamentos g WHERE g.id_pedido = x.id)
                     AND EXISTS (SELECT 1 FROM stg.itens_pedidos i WHERE i.id_pedido = x.id)
                     AND NOT EXISTS (SELECT 1 FROM public.fato_pedidos f WHERE f.id_pedido = x.id))
                + (SELECT count(*) FROM stg.carga_pedidos c WHERE NOT EXISTS
                     (SELECT 1 FROM public.fato_entregas f WHERE f.id_pedido = c.id_pedido AND f.id_transporte = c.id_transporte)))")
  set -- $r
  if [ $# -ne 3 ]; then
    falhou "não consegui conferir o resto do DW"
  else
    [ "$1" = 0 ] && passou "a dim_pessoas continua com uma versão por endereço da staging, e uma atual por pessoa" \
      || falhou "a dim_pessoas não fecha mais com a staging (uma versão por endereço, uma atual por pessoa, sem sobreposição): se mudou o transacional, rode make etl"
    [ "$2" = 0 ] && passou "as compras dos outros clientes continuam na versão certa" \
      || falhou "$2 linha(s) de fatos de outros clientes apontam para a versão errada"
    [ "$3" = 0 ] && passou "nenhuma compra sumiu das fatos" \
      || falhou "$3 compra(s) ou entrega(s) da staging sumiram das fatos: rode make etl"
  fi
fi
