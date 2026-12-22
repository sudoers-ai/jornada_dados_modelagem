#!/usr/bin/env bash
# Plano B do make instalar: o registro de imagens (ghcr.io) nao entregou a caixa de
# ferramentas ou os dados da Liga. Chamado pelo Makefile, que exporta FAMILIA e MOMENTO.
#   1. as imagens ja estao neste computador? segue com elas;
#   2. senao, constroi da copia local (make liga-construir, do liga.mk);
#   3. confere o que ficou pronto e, se faltou, diz o que falta e sai com erro.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/comum.sh
IMAGENS="ghcr.io/sudoers-ai/liga-base:$FAMILIA ghcr.io/sudoers-ai/liga-dados:$MOMENTO"

faltando() {
  local i
  for i in $IMAGENS; do docker image inspect "$i" >/dev/null 2>&1 || echo "$i"; done
}

echo
echo -e "  ${A}⚠️  Não consegui baixar as ferramentas da Jornada${F}: o registro de imagens (ghcr.io)"
echo "     está fora do ar, ou a sua internet caiu."
if [ -z "$(faltando)" ]; then
  echo -e "  ${V}✅${F} Elas já estão guardadas neste computador: vou seguir com as que você tem."
  echo
  exit 0
fi

echo "  Plano B: vou construir da cópia que veio com o curso (ferramentas/familia/)."
echo "  Leva alguns minutos."
echo
make --no-print-directory liga-construir
falta=$(faltando)
echo
if [ -n "$falta" ]; then
  echo -e "  ${R}❌${F} O plano B não deu conta. Ainda falta:"
  for i in $falta; do echo "       $i"; done
  echo "     Sem isso o curso não roda. Nada do que você já fez foi perdido."
  echo -e "     Espere um pouco e tente de novo: ${N}make instalar${F}"
  echo
  exit 1
fi
echo -e "  ${V}✅${F} Plano B pronto: as ferramentas foram construídas neste computador."
echo
