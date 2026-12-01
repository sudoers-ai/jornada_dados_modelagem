#!/usr/bin/env bash
# Cores e funcoes usadas pelo status.sh e pelo conferir.sh.
# Tudo aqui so LE o ambiente: nenhum container e criado, parado ou alterado.
V="\033[92m"; A="\033[93m"; R="\033[91m"; C="\033[90m"; N="\033[1m"; F="\033[0m"

# servico (o nome usado em `make logs s=NOME`) e o container dele
SERVICOS="postgres_oltp postgres_dw metabase_db metabase"
container() {
  case "$1" in
    postgres_oltp) echo modelagem_oltp ;;
    postgres_dw)   echo modelagem_dw ;;
    metabase_db)   echo modelagem_metabase_db ;;
    metabase)      echo modelagem_metabase ;;
  esac
}

# estado de um servico: healthy (pronto), starting (iniciando), exited
# (parado), ausente (nunca foi criado)...
saude() {
  local e
  e=$(docker inspect -f '{{if .State.Health}}{{if eq .State.Status "running"}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}{{else}}{{.State.Status}}{{end}}' "$(container "$1")" 2>/dev/null | tr -d '[:space:]')
  echo "${e:-ausente}"
}

# roda um script Python na caixa de ferramentas (o mesmo container do make validar)
ferramentas() { docker compose --progress quiet run --rm ferramentas "$@"; }
