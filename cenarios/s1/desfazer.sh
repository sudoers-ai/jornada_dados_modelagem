# s1: apaga o pedido do parceiro nos dois bancos e roda a carga de novo
# (o ETL que o aluno mudou e a quarentena ficam: sao trabalho dele)
. cenarios/s1/apagar.sh
if [ -f "$ESTADO/s1.pedido" ]; then
  s1_apagar "$(cat "$ESTADO/s1.pedido")"
  rm -f "$ESTADO/s1.pedido"
  [ -n "${S1_SEM_CARGA:-}" ] || carga_dw || true
fi
true
