#!/usr/bin/env bash
# ==========================================================================
# make conferir e=N - "fiz certo?"
#
# Confere UMA etapa da trilha, item por item, olhando o ESTADO do ambiente
# (tabelas, linhas, dashboards), e nao o que voce digitou. So le: nao altera
# nada. Cada ❌ diz, entre parenteses, qual trecho do roteiro resolve.
#
#   scripts/conferir.sh 0   ambiente                 (README.md)
#   scripts/conferir.sh 1   conhecer o legado        (modelagem/01_legado)
#   scripts/conferir.sh 2   as tres demandas         (modelagem/02_demandas)
#   scripts/conferir.sh 3   evoluir o transacional   (modelagem/03_evolucao_oltp)
#   scripts/conferir.sh 4   historico e streaming    (data_simulator)
#   scripts/conferir.sh 5   o DW de hoje             (modelagem/04_dw_legado)
#   scripts/conferir.sh 6   evoluir o dimensional    (modelagem/05_evolucao_dw)
#   scripts/conferir.sh 7   o ETL novo               (etl)
#   scripts/conferir.sh 8   dashboards               (dashboard)
#   scripts/conferir.sh 9   regras de validacao      (validacao)
#
# As conferencias em si estao em tests/trilha.py.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh

e="${1:-}"
case "$e" in
  [0-9]) ;;
  *)
    echo "uso: make conferir e=N   (N é a etapa, de 0 a 9)"
    echo "     0 ambiente | 1 legado | 2 demandas | 3 transacional | 4 histórico e streaming"
    echo "     5 DW de hoje | 6 dimensional | 7 ETL novo | 8 dashboards | 9 validação"
    exit 1 ;;
esac

if ! docker info >/dev/null 2>&1; then
  echo; echo -e "  ${R}❌${F} O Docker não está respondendo. Ele está aberto? (make verificar)"; echo; exit 1
fi

# o estado de cada servico, no formato servico=estado,servico=estado
estados=""; criados=0
for s in $SERVICOS; do
  st=$(saude "$s")
  [ "$st" != ausente ] && criados=$((criados + 1))
  estados="$estados${estados:+,}$s=$st"
done

if [ "$criados" = 0 ]; then
  echo
  echo -e "  ${R}❌${F} Nenhum serviço no ar. Suba o ambiente com ${N}make subir${F} e confira de novo."
  echo; exit 1
fi

# Da etapa 1 em diante os dois bancos precisam estar prontos. Se estiverem
# so iniciando, espera; se estiverem parados, diz o que fazer.
if [ "$e" != 0 ]; then
  fora=""
  for s in postgres_oltp postgres_dw; do
    case "$(saude "$s")" in healthy|starting) ;; *) fora="$fora $s" ;; esac
  done
  if [ -n "$fora" ]; then
    echo
    echo -e "  ${R}❌${F} Fora do ar:$fora. Rode ${N}make subir${F} (e veja o estado com: make status)"
    echo; exit 1
  fi
  bash scripts/esperar.sh || exit 1
fi

ferramentas python tests/trilha.py conferir "$e" "$estados"
