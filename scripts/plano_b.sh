#!/usr/bin/env bash
# O make instalar nao conseguiu baixar as imagens: o que dizer ao aluno, e da para seguir?
# Chamado pelo Makefile, que exporta FAMILIA e MOMENTO. Nada e construido aqui.
#   1. o Docker responde? senao, o problema e ele, e nao a internet;
#   2. TODAS as imagens do curso ja estao neste computador? avisa e segue;
#   3. senao, tenta baixar mais uma vez e, se falhar, diz o motivo e para com erro.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/comum.sh

docker_ok() {
  docker info >/dev/null 2>&1 && return 0
  echo; echo -e "  ${R}❌${F} O Docker não está respondendo. Ele está aberto? (make verificar)"; echo
  return 1
}

# sai com 0 so se o compose diz quais sao as imagens e todas existem aqui
tem_tudo() {
  local lista i
  lista=$(docker compose --profile ferramentas config --images 2>/dev/null) || return 1
  [ -n "$lista" ] || return 1
  for i in $lista; do docker image inspect "$i" >/dev/null 2>&1 || return 1; done
}

docker_ok || exit 1
if tem_tudo; then
  echo
  echo -e "  ${A}⚠️  Não consegui baixar as ferramentas da Jornada agora.${F}"
  echo "     Mas tudo o que o curso usa já está neste computador: vou seguir com o que você tem."
  echo
  exit 0
fi

echo
echo "  O download falhou. Tentando mais uma vez..."
log=$(mktemp); trap 'rm -f "$log"' EXIT
docker compose --profile ferramentas pull 2>&1 | tee "$log" && exit 0

# deu errado de novo: por que?
if grep -qiE 'no space left|not enough space|disk quota' "$log"; then
  echo
  echo -e "  ${R}❌${F} O disco está cheio: as ferramentas da Jornada não couberam."
  echo "     Libere uns 5 GB (lixeira e downloads antigos são um bom começo) e rode de novo: make instalar."
  echo "     Para ver quanto o Docker ocupa: docker system df"
  echo
  exit 1
fi
docker_ok || exit 1
echo
echo -e "  ${R}❌${F} Não consegui baixar as ferramentas da Jornada."
echo "     Confira a sua internet e rode de novo: make instalar."
echo "     Se continuar, avise na Recepção da Liga."
motivo=$(grep -iE 'error|denied|timeout|unknown|failed|not found' "$log" | tail -1 | cut -c1-200)
[ -n "$motivo" ] && echo -e "     ${C}O Docker disse: $motivo${F}"
echo
exit 1
