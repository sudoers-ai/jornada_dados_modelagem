#!/usr/bin/env bash
# ==========================================================================
# Os chamados do dia a dia: um problema de verdade, criado no seu ambiente.
#
#   make cenario c=j1     abre o chamado j1 (cria o problema e mostra o pedido)
#   make dica c=j1        a proxima dica (sao 3: onde olhar, o que esta errado,
#                         como resolver)
#   make conferir c=j1    resolveu? sem estragar o resto?
#   make cenarios         os chamados: abertos, resolvidos e as dicas vistas
#   make cenario c=0      desfaz os chamados abertos (os seus arquivos ficam)
#
# Cada chamado e uma pasta em cenarios/<c>/ (veja cenarios/README.md). O
# estado fica em .cenarios/, fora do git. O repositorio nao sabe de moedas:
# o relogio e as moedas sao da Jornada.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.." && . scripts/comum.sh

ESTADO=.cenarios
ORDEM="j1 j2 j3 p1 p2 p3 s1 s2 s3"
mkdir -p "$ESTADO"

# negrito de verdade (bytes), para o sed do md(); \140 e a crase
NB=$(printf '\033[1m'); NF=$(printf '\033[0m'); CRASE=$(printf '\140')

existentes() { local c; for c in $ORDEM; do [ -f "cenarios/$c/chamado.md" ] && echo "$c"; done; return 0; }
existe()     { [ -n "$1" ] && [ -f "cenarios/$1/chamado.md" ]; }
titulo()     { sed -n 's/^# //p' "cenarios/$1/chamado.md" | head -1; }
agora()      { date +%Y-%m-%dT%H:%M:%S; }
md() {   # markdown simples, legivel no terminal
  sed -E -e '/^[[:space:]]*<!--.*-->[[:space:]]*$/d' -e "s/^#+ (.*)/${NB}\1${NF}/" -e "s/\*\*([^*]+)\*\*/${NB}\1${NF}/g" \
         -e 's/^>/│/' -e 's/^/  /' "$1" | tr -d "$CRASE"
}
desconhecido() {
  echo -e "${R}❌ Chamado desconhecido: ${1:-(vazio)}.${F} Os que existem: $(existentes | tr '\n' ' ')"
  exit 1
}

# ---- o que os scripts de cada chamado (abrir.sh, desfazer.sh, conferir.sh) usam
FALHAS=""
passou() { echo -e "  ${V}✅${F} $*"; }
falhou() { echo -e "  ${R}❌${F} $*"; [ -n "$FALHAS" ] || FALHAS="$*"; }
recusa() { echo; echo -e "${R}❌ $*${F}"; exit 1; }          # falta um pre-requisito
precisa_no_ar() {   # servicos do comum.sh: postgres_oltp, postgres_dw, metabase...
  local s fora=""
  for s in "$@"; do [ "$(saude "$s")" = healthy ] || fora="$fora $s"; done
  [ -z "$fora" ] || recusa "Fora do ar:$fora. Rode: make subir   (e veja: make status)"
}
# uma consulta no TRANSACIONAL (devolve so o valor) e um arquivo .sql nele
PG_QUIETO="PGOPTIONS=--client-min-messages=warning"
oltp()     { docker exec -i -e "$PG_QUIETO" modelagem_oltp psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers -c "$1" 2>/dev/null; }
sql_oltp() { docker exec -i -e "$PG_QUIETO" modelagem_oltp psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers < "$1"; }
historico_carregado() { [ "$(oltp "SELECT count(*) > 0 FROM public.pedidos")" = t ]; }
# o mesmo no DIMENSIONAL (DW)
dw()     { docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw -c "$1" 2>/dev/null; }
sql_dw() { docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw < "$1"; }
# varios comandos numa sessao so, lidos da entrada (para testar algo dentro de uma
# transacao desfeita): devolve o resultado de cada SELECT, uma linha por resultado
oltp_sessao() { docker exec -i -e "$PG_QUIETO" modelagem_oltp psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers 2>/dev/null; }
dw_sessao()   { docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -At -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw 2>/dev/null; }
# a etapa 7 feita: o DW novo, carregado pelo ETL (a staging existe e a fato tem linhas)
dw_carregado() {
  [ "$(dw "SELECT to_regclass('stg.pedidos') IS NOT NULL AND EXISTS (SELECT 1 FROM public.fato_pedidos)
              AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public'
                          AND table_name = 'dim_pessoas' AND column_name = 'dt_inicio')")" = t ]
}
# a carga do DW, os mesmos passos do make etl (sem a conferencia do modelo, e em silencio)
carga_dw() {
  local f
  for f in etl/sql/*.sql; do
    docker exec -i -e "$PG_QUIETO" modelagem_dw psql -X -q -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw \
      -f "/repo/$f" >/dev/null 2>&1 || return 1
  done
}

# -------------------------------------------------------------- comandos
abrir() {
  local c="$1" x feitos=""
  if [ "$c" = 0 ]; then
    for x in $(existentes); do
      [ -f "$ESTADO/$x.aberto" ] || continue
      ( CHAMADO=$x; . "cenarios/$x/desfazer.sh" )
      rm -f "$ESTADO/$x.aberto"; feitos="$feitos $x"
    done
    if [ -z "$feitos" ]; then echo "  Nenhum chamado aberto. Para ver todos: make cenarios"; return 0; fi
    echo -e "${V}✅ Desfeito(s):$feitos.${F} Os seus arquivos em chamados/ continuam lá."
    return 0
  fi
  existe "$c" || desconhecido "$c"
  if [ -f "cenarios/$c/consulta.sql" ]; then
    mkdir -p chamados
    if [ -f "chamados/$c.sql" ] && ! cmp -s "chamados/$c.sql" "cenarios/$c/consulta.sql"; then
      cp "chamados/$c.sql" "chamados/$c.anterior.sql"
      echo -e "  ${C}A versão que você tinha de chamados/$c.sql ficou em chamados/$c.anterior.sql${F}"
    fi
    cp "cenarios/$c/consulta.sql" "chamados/$c.sql"
  fi
  ( CHAMADO=$c; . "cenarios/$c/abrir.sh" ) || exit 1
  agora > "$ESTADO/$c.aberto"
  rm -f "$ESTADO/$c.resolvido"
  echo
  md "cenarios/$c/chamado.md"
  echo
  echo -e "  ${N}✅ Conferir:${F} make conferir c=$c      ${N}💡 Travou?${F} make dica c=$c"
  echo
  echo -e "${V}✅ Chamado $c aberto.${F}"
}

dica() {
  local c="$1" n i
  existe "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.aberto" ] && [ ! -f "$ESTADO/$c.resolvido" ]; then
    echo -e "${R}❌ Abra o chamado primeiro:${F} make cenario c=$c"; exit 1
  fi
  n=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
  if [ "$n" -ge 3 ]; then
    echo "  Você já viu as 3 dicas. Aqui estão de novo:"; echo
    for i in 1 2 3; do md "cenarios/$c/dica$i.md"; echo; done
    return 0
  fi
  n=$((n + 1))
  echo; md "cenarios/$c/dica$n.md"; echo
  echo "$n" > "$ESTADO/$c.dicas"
  if [ "$n" -lt 3 ]; then echo -e "  ${C}(dica $n de 3; a próxima: make dica c=$c)${F}"; else echo -e "  ${C}(dica 3 de 3)${F}"; fi
}

listar() {
  local nivel l nome deste c s d
  echo; echo -e "  ${N}Chamados do dia a dia${F}  ${C}(abra um com: make cenario c=j1)${F}"
  for nivel in "j:🟢 Júnior" "p:🟡 Pleno" "s:🔴 Sênior"; do
    l=${nivel%%:*}; nome=${nivel#*:}; echo
    deste=$(existentes | grep "^$l" || true)
    if [ -z "$deste" ]; then echo -e "  $nome  ${C}(ainda não chegaram)${F}"; continue; fi
    echo "  $nome"
    for c in $deste; do
      if [ -f "$ESTADO/$c.resolvido" ]; then s="${V}✅ resolvido${F}"
      elif [ -f "$ESTADO/$c.aberto" ]; then s="${A}⏳ aberto${F}"
      else s="${C}—${F}"; fi
      d=$(cat "$ESTADO/$c.dicas" 2>/dev/null || echo 0)
      [ "$d" -gt 0 ] && s="$s ${C}· $d dica(s)${F}"
      echo -e "    $c  $(titulo "$c")  $s"
    done
  done
  echo
}

conferir() {
  local c="$1"
  existe "$c" || desconhecido "$c"
  if [ ! -f "$ESTADO/$c.aberto" ]; then
    echo -e "${R}❌ O chamado $c não está aberto. Abra com: make cenario c=$c${F}"; exit 1
  fi
  echo; echo -e "  ${N}$c${F} — $(titulo "$c")"
  CHAMADO=$c
  . "cenarios/$c/conferir.sh"
  echo
  if [ -n "$FALHAS" ]; then echo -e "${R}❌ Ainda não: $FALHAS${F}"; exit 1; fi
  agora > "$ESTADO/$c.resolvido"
  echo -e "${V}✅ Chamado $c resolvido.${F}"
}

case "${1:-}" in
  abrir|conferir)
    docker info >/dev/null 2>&1 || { echo -e "${R}❌ O Docker não está respondendo. Ele está aberto? (make verificar)${F}"; exit 1; }
    "$1" "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  dica)   dica "$(echo "${2:-}" | tr 'A-Z' 'a-z')" ;;
  listar) listar ;;
  *) echo "uso: bash scripts/cenario.sh abrir|dica|conferir <c>   |   bash scripts/cenario.sh listar"; exit 2 ;;
esac
