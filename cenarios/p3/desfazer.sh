# p3: apaga o rastreio e o painel (os indices que o aluno criou vao junto)
oltp "DROP TABLE IF EXISTS chamados.rastreamento CASCADE" >/dev/null
for v in painel_resumo_status painel_em_transito painel_atrasos painel_ultimos_eventos; do
  oltp "DROP VIEW IF EXISTS chamados.$v CASCADE" >/dev/null \
    || oltp "DROP MATERIALIZED VIEW IF EXISTS chamados.$v CASCADE" >/dev/null \
    || oltp "DROP TABLE IF EXISTS chamados.$v CASCADE" >/dev/null
done
rm -f "$ESTADO/p3.rastreio" "$ESTADO/p3.views"
true
