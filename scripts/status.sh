#!/usr/bin/env bash
# ==========================================================================
# make status - "onde eu parei?"
#
# Mostra os servicos e, para cada etapa da trilha, o que ja foi feito. E o
# comando do comeco de cada sessao de estudo. So le: nao altera nada.
#
# O detalhe de uma etapa, item por item:  make conferir e=N
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh

if ! docker info >/dev/null 2>&1; then
  echo; echo -e "  ${R}❌${F} O Docker não está respondendo. Ele está aberto? (make verificar)"; echo; exit 1
fi

echo
prontos=0; criados=0; linha=""
for s in $SERVICOS; do
  case "$(saude "$s")" in
    healthy)  prontos=$((prontos + 1)); criados=$((criados + 1)); bola="${V}●${F}" ;;
    starting) criados=$((criados + 1)); bola="${A}●${F}" ;;
    ausente)  bola="${C}○${F}" ;;
    *)        criados=$((criados + 1)); bola="${R}●${F}" ;;
  esac
  linha="$linha${linha:+   }$bola $s"
done

if [ "$criados" = 0 ]; then
  echo -e "  ${N}serviços${F}  ${C}nenhum no ar${F}"
  echo
  echo -e "  Suba o ambiente com ${N}make subir${F} (o seu progresso fica guardado entre uma aula e outra)."
  echo; exit 0
fi

echo -e "  ${N}serviços${F}  $prontos de 4 prontos"
echo -e "   $linha"
if [ "$prontos" -lt 4 ]; then
  echo -e "   ${C}● verde: pronto   ● amarelo: iniciando (espere e rode de novo)   ● vermelho: parado   ○ não criado${F}"
  echo -e "   ${C}Parado ou não criado? Rode make subir. O motivo de um serviço não subir: make logs s=NOME${F}"
fi
if [ "$(docker inspect -f '{{.State.Status}}' modelagem_streaming 2>/dev/null)" = running ]; then
  echo -e "   ${A}●${F} streaming ligado em segundo plano ${C}(acompanhe: make streaming-logs | desligue: make streaming-parar)${F}"
fi
echo

if [ "$(saude postgres_oltp)" != healthy ] || [ "$(saude postgres_dw)" != healthy ]; then
  echo -e "  ${A}Os dois bancos (postgres_oltp e postgres_dw) precisam estar prontos para mostrar as etapas.${F}"
  echo; exit 0
fi

ferramentas python tests/trilha.py status
