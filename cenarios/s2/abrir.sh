# s2: o relatorio de custo da Logistica (com a dimensao tipo 1), o reajuste da Barato Fretes
# no transacional e a carga da noite, que sobrescreve o custo antigo no DW
precisa_no_ar postgres_oltp postgres_dw
dw_carregado || recusa "Este chamado vem depois da etapa 7: o DW novo, carregado pelo ETL (make etl). Confira com: make conferir e=7"
. cenarios/s2/passos.sh
S2_SEM_CARGA=1; . cenarios/s2/desfazer.sh; unset S2_SEM_CARGA      # o que ficou de uma abertura anterior
t=$(oltp "SELECT id || ' ' || custo_por_kg || ' ' || round(custo_por_kg * 1.25, 2) FROM public.transportadoras WHERE nome = 'Barato Fretes'")
set -- $t
[ $# -eq 3 ] || recusa "Não achei a Barato Fretes no transacional: o histórico (make historico) a cadastra."
dw "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
sql_dw chamados/s2.sql >/dev/null || recusa "Não consegui criar o relatório chamados.custo_frete_mensal."
oltp "UPDATE public.transportadoras SET custo_por_kg = $3 WHERE id = $1" >/dev/null || recusa "Não consegui registrar o reajuste."
echo "$1 $2 $3" > "$ESTADO/s2.reajuste"
oltp "SELECT updated_at FROM public.transportadoras WHERE id = $1" > "$ESTADO/s2.quando"
# a carga da noite: a ponte, a staging e a dim_transportadora (o passo 05 sobrescreve o custo)
s2_passos 00 01 05 || recusa "O ETL não rodou: rode make etl, veja o erro e abra o chamado de novo."
