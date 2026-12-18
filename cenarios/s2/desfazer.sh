# s2: desfaz o reajuste no transacional, devolve o custo ao DW e apaga a view
# (a tabela de vigencia que o aluno criou fica: e trabalho dele)
. cenarios/s2/passos.sh
if [ -f "$ESTADO/s2.reajuste" ]; then
  set -- $(cat "$ESTADO/s2.reajuste")      # id, custo antigo, custo novo
  oltp "UPDATE public.transportadoras SET custo_por_kg = $2 WHERE id = $1 AND custo_por_kg = $3" >/dev/null
  [ -n "${S2_SEM_CARGA:-}" ] || s2_passos 00 01 05 || true
fi
dw "DROP VIEW IF EXISTS chamados.custo_frete_mensal" >/dev/null
rm -f "$ESTADO/s2.reajuste" "$ESTADO/s2.quando"
true
