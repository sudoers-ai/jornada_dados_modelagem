# s2: roda alguns passos do ETL, em silencio (s2_passos 00 01 05)
s2_passos() {
  local p f
  for p in "$@"; do
    for f in etl/sql/${p}_*.sql; do
      docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw \
        -f "/repo/$f" >/dev/null 2>&1 || return 1
    done
  done
}
