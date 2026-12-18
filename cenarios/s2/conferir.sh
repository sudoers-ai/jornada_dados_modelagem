# s2: o previsto de cada mes usa o custo que valia na saida do caminhao; um reajuste de teste
# (numa transacao desfeita) vale so dali para a frente; o modelo do DW continua o do contrato.
# As datas mudam com o dia em que o chamado foi aberto: tudo e calculado na hora.
precisa_no_ar postgres_oltp postgres_dw
set -- $(cat "$ESTADO/s2.reajuste" 2>/dev/null)
tid=${1:-0}; antigo=${2:-0}; novo=${3:-0}
quando=$(cat "$ESTADO/s2.quando" 2>/dev/null)
# o mes de cada caminhao, os numeros que nao dependem do custo, e o previsto com o custo de cada saida
certo() {   # $1: a regra do custo de cada linha da fato (f) e da stg.transportadoras (c)
  echo "SELECT date_trunc('month', f.dt_saida)::date AS mes, t.nome::text AS transportadora, count(*) AS entregas,
               round(sum(f.peso_gramas) / 1000.0, 1) AS peso_kg, sum(f.valor_frete) AS frete_pago,
               round(sum(f.peso_gramas / 1000.0 * ($1)), 2) AS frete_previsto
        FROM public.fato_entregas f
        JOIN public.dim_transportadora t ON t.sk_transportadora = f.sk_transportadora
        JOIN stg.transportadoras c ON c.id = t.id
        GROUP BY 1, 2"
}
compara() {  # quantas linhas do relatorio diferem da conta certa: "previsto outros"
  echo "WITH certo AS ($1),
             aluno AS (SELECT mes::date AS mes, transportadora::text AS transportadora, entregas::bigint AS entregas,
                              peso_kg::numeric AS peso_kg, frete_pago::numeric AS frete_pago,
                              frete_previsto::numeric AS frete_previsto FROM chamados.custo_frete_mensal)
        SELECT (SELECT count(*) FROM certo c LEFT JOIN aluno a USING (mes, transportadora)
                WHERE a.frete_previsto IS NULL OR abs(a.frete_previsto - c.frete_previsto) > 1) || ' ' ||
               ((SELECT count(*) FROM certo c LEFT JOIN aluno a USING (mes, transportadora)
                 WHERE a.entregas IS DISTINCT FROM c.entregas OR abs(a.peso_kg - c.peso_kg) > 0.1
                    OR abs(a.frete_pago - c.frete_pago) > 0.01)
                + (SELECT count(*) FROM aluno a WHERE NOT EXISTS (SELECT 1 FROM certo c
                   WHERE c.mes = a.mes AND c.transportadora = a.transportadora)))"
}
if [ -z "$quando" ] || [ "$tid" = 0 ]; then
  falhou "não achei o reajuste deste chamado (o ambiente foi limpo ou refeito): abra de novo com make cenario c=s2"
elif [ "$(oltp "SELECT custo_por_kg FROM public.transportadoras WHERE id = $tid")" != "$novo" ]; then
  falhou "o reajuste da Barato Fretes não está mais no transacional: ele é de verdade, e o conserto é no DW"
elif [ "$(dw "SELECT (SELECT count(*) FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'dim_transportadora') = 5
                 AND (SELECT count(*) FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'fato_entregas') = 17
                 AND (SELECT count(*) = count(DISTINCT id) FROM public.dim_transportadora)")" != t ]; then
  falhou "a dim_transportadora ou a fato_entregas mudou de estrutura: o modelo do DW é o contrato, e o make etl recusa rodar (veja com make conferir-dw)"
elif grep -v '^[[:space:]]*--' chamados/s2.sql | grep -Eiq '^[[:space:]]*(BEGIN|COMMIT|ROLLBACK|START[[:space:]]+TRANSACTION)[[:space:]]*;'; then
  falhou "o chamados/s2.sql tem BEGIN ou COMMIT: a carga da noite roda o arquivo dentro da transação dela (tire esses comandos)"
elif ! sql_dw chamados/s2.sql >/dev/null 2>&1 || ! sql_dw chamados/s2.sql >/dev/null 2>&1; then
  falhou "o chamados/s2.sql deu erro: rode make sql-dw f=chamados/s2.sql e veja a mensagem"
elif [ "$(dw "SELECT to_regclass('chamados.custo_frete_mensal') IS NOT NULL")" != t ]; then
  falhou "a view chamados.custo_frete_mensal não existe: o chamados/s2.sql precisa criá-la"
else
  passou "o reajuste continua no transacional, e o modelo do DW continua o do contrato"
  # 1) com os dados de hoje: a Barato Fretes usa o preco antigo antes do reajuste
  regra="CASE WHEN t.id = $tid AND f.dt_saida < '$quando' THEN $antigo ELSE c.custo_por_kg END"
  r=$(dw "$(compara "$(certo "$regra")")")
  set -- $r
  if [ $# -ne 2 ]; then
    falhou "não consegui ler a view: ela precisa ter as colunas mes, transportadora, entregas, peso_kg, frete_pago e frete_previsto"
  else
    [ "$1" = 0 ] && passou "o frete previsto de cada mês usa o custo que valia na saída do caminhão" \
      || falhou "$1 linha(s) do relatório com o frete previsto errado: cada caminhão usa o custo por kg que valia no dia da saída (a Barato Fretes, o de antes do reajuste)"
    [ "$2" = 0 ] && passou "as entregas, o peso e o frete pago de cada mês continuam os mesmos" \
      || falhou "$2 linha(s) do relatório com as entregas, o peso ou o frete pago diferentes da fato_entregas"
    # 2) um reajuste de teste em outra transportadora, e dois caminhoes que saem amanha (tudo desfeito no fim)
    outra=$(dw "SELECT id || ' ' || custo_por_kg || ' ' || replace(nome, ' ', '_') FROM stg.transportadoras WHERE id <> $tid ORDER BY custo_por_kg DESC, id LIMIT 1")
    set -- $outra
    oid=$1; ocusto=$2; onome=${3//_/ }
    regra2="CASE WHEN t.id = $oid THEN (CASE WHEN f.dt_saida >= localtimestamp THEN $ocusto + 1 ELSE $ocusto END)
                 WHEN t.id = $tid AND f.dt_saida < '$quando' THEN $antigo ELSE c.custo_por_kg END"
    t=$(dw_sessao <<SQL
BEGIN;
\o /dev/null
UPDATE stg.transportadoras SET custo_por_kg = custo_por_kg + 1, updated_at = localtimestamp WHERE id = $oid;
\i /repo/etl/sql/05_dim_transportadora.sql
\i /repo/chamados/s2.sql
INSERT INTO public.fato_entregas (id_transporte, id_pedido, sk_transportadora, sk_pessoa, sk_localidade, sk_tempo_saida,
       dt_saida, dt_entrega_prevista, peso_gramas, valor_frete, is_entregue, is_atrasada)
SELECT -f.sk_transportadora, f.id_pedido, f.sk_transportadora, f.sk_pessoa, f.sk_localidade,
       to_char(localtimestamp + interval '1 day', 'YYYYMMDD')::integer,
       localtimestamp + interval '1 day', localtimestamp + interval '3 days', 100000, 0, false, false
FROM (SELECT DISTINCT ON (d.id) e.* FROM public.fato_entregas e
      JOIN public.dim_transportadora d ON d.sk_transportadora = e.sk_transportadora
      WHERE d.id IN ($tid, $oid) ORDER BY d.id, e.sk_id) f;
\o
SELECT 'S2 ' || x FROM ($(compara "$(certo "$regra2")")) AS r(x);
ROLLBACK;
SQL
)
    set -- $(echo "$t" | sed -n 's/^S2 //p')
    if [ $# -ne 2 ]; then
      falhou "com um reajuste de teste (a $onome, mais R\$ 1,00 por kg, desfeito no fim), o chamados/s2.sql deu erro ou a view não leu"
    elif [ "$1" = 0 ]; then
      passou "um reajuste novo (testei a $onome, mais R\$ 1,00 por kg, e desfiz) vale só para os caminhões que saem depois dele"
    else
      falhou "com um reajuste novo (testei a $onome, mais R\$ 1,00 por kg, e desfiz), $1 linha(s) do relatório ficaram erradas: o passado não pode mudar, e o caminhão que sai depois usa o preço novo"
    fi
  fi
fi
