# s3: a ponte do DW para o transacional (o schema oltp do passo 00 do ETL); refeita se faltar
s3_ponte() {
  [ "$(dw "SELECT to_regclass('oltp.pedidos') IS NOT NULL")" = t ] && return 0
  docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw \
    -f /repo/etl/sql/00_conexao_oltp.sql >/dev/null 2>&1
}
