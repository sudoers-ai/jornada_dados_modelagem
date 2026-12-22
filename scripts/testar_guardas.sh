#!/usr/bin/env bash
# ==========================================================================
# (manutencao, sem Docker) prova as guardas das provas:
#   1. a prova que mexe no que e do aluno so roda com CI=true ou SIM=1;
#      sem isso explica, sai com erro e nao apaga nada;
#   2. SOLUCOES/s= que nao existe para com erro (antes saia 0 sem testar nada).
# Roda num diretorio de mentira com um docker que sempre falha: nao toca no
# seu ambiente. O make testar-docs chama este script.
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.."
falhas=0
fal() { echo "  X $*"; falhas=$((falhas + 1)); }
ok()  { echo "  ok $*"; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/repo/scripts" "$tmp/repo/cenarios" "$tmp/repo/chamados" "$tmp/vazia"
printf '#!/bin/sh\nexit 1\n' > "$tmp/bin/docker"; chmod +x "$tmp/bin/docker"
cp scripts/*.sh "$tmp/repo/scripts/"
echo "trabalho do aluno" > "$tmp/repo/chamados/j1.sql"
run() { # run <comando...>: roda na copia, com o docker de mentira na frente do PATH
  ( cd "$tmp/repo" && export PATH="$tmp/bin:$PATH" && "$@" 2>&1 )
}

# --- 1. a guarda
if [ -f scripts/guarda_prova.sh ]; then
  out=$(env -u CI -u SIM bash scripts/guarda_prova.sh 2>&1); rc=$?
  if [ $rc -ne 0 ] && grep -q "Nada foi apagado" <<< "$out"; then ok "sem CI nem SIM a guarda recusa e explica"
  else fal "a guarda deveria recusar (codigo $rc) e dizer 'Nada foi apagado'"; fi
  CI=true bash scripts/guarda_prova.sh >/dev/null 2>&1 && ok "CI=true libera" || fal "CI=true deveria liberar"
  SIM=1 bash scripts/guarda_prova.sh >/dev/null 2>&1 && ok "SIM=1 libera" || fal "SIM=1 deveria liberar"
  CI=false SIM=0 bash scripts/guarda_prova.sh >/dev/null 2>&1 && fal "CI=false SIM=0 nao deveria liberar" || ok "CI=false e SIM=0 nao liberam"
else
  fal "falta scripts/guarda_prova.sh"
fi

# --- 2. o testar_cenarios sem CI/SIM nao apaga nada
out=$(run env -u CI -u SIM bash scripts/testar_cenarios.sh); rc=$?
if [ $rc -ne 0 ] && ! grep -q "chamados testados" <<< "$out" && [ -f "$tmp/repo/chamados/j1.sql" ]; then
  ok "testar_cenarios sem CI/SIM sai com erro e deixa chamados/ como estava"
else fal "testar_cenarios sem CI/SIM deveria sair com erro sem tocar em chamados/ (codigo $rc)"; fi

# --- 3. pasta de solucoes que nao existe
out=$(run env CI=true bash scripts/testar_cenarios.sh "$tmp/nao/existe"); rc=$?
if [ $rc -ne 0 ] && ! grep -q "chamados testados" <<< "$out" && grep -q "pasta de solu.*existe" <<< "$out"; then
  ok "s=pasta inexistente: erro claro, sem 'chamados testados'"
else fal "s=pasta inexistente deveria sair com erro e dizer que nao existe (codigo $rc)"; fi
out=$(run env CI=true bash scripts/testar_cenarios.sh "$tmp/vazia"); rc=$?
[ $rc -eq 0 ] && grep -q "chamados testados" <<< "$out" && ok "s=pasta existente segue normal" \
  || fal "s=pasta existente deveria seguir (codigo $rc)"

# --- 4. o Makefile: a guarda e a conferencia da pasta vem antes do subir
mk() { env -u MAKEFLAGS -u MAKELEVEL -u MFLAGS -u CI -u SIM make --no-print-directory "$@" 2>&1; }
mk guarda-prova >/dev/null && fal "make guarda-prova sem CI/SIM deveria falhar" || ok "make guarda-prova sem CI/SIM falha"
env -u MAKEFLAGS -u MAKELEVEL -u MFLAGS CI=true make --no-print-directory guarda-prova >/dev/null 2>&1 \
  && ok "make guarda-prova com CI=true passa" || fal "make guarda-prova com CI=true deveria passar"
out=$(mk solucoes-existem SOLUCOES="$tmp/nao/existe"); rc=$?
[ $rc -ne 0 ] && grep -q "pasta de solu.*existe" <<< "$out" && ok "make solucoes-existem recusa pasta inexistente" \
  || fal "make solucoes-existem deveria recusar pasta inexistente (codigo $rc)"
mk solucoes-existem SOLUCOES="$tmp/vazia" >/dev/null && ok "make solucoes-existem aceita pasta existente" \
  || fal "make solucoes-existem deveria aceitar pasta existente"
ordem() { # ordem <alvo> <o que vem primeiro> <o que vem depois> [vars...]
  local alvo="$1" a="$2" b="$3"; shift 3
  local n1 n2
  out=$(env -u MAKEFLAGS -u MAKELEVEL -u MFLAGS make -n --no-print-directory "$alvo" "$@" 2>&1)
  n1=$(grep -n -m1 -- "$a" <<< "$out" | cut -d: -f1)
  n2=$(grep -n -m1 -- "$b" <<< "$out" | cut -d: -f1)
  if [ -n "$n1" ] && [ -n "$n2" ] && [ "$n1" -lt "$n2" ]; then ok "$alvo: '$a' vem antes de '$b'"
  else fal "$alvo: '$a' deveria vir antes de '$b' (linhas '$n1' e '$n2')"; fi
}
ordem testar-sem-solucao "guarda_prova.sh" "up -d"
ordem testar-com-solucao "test -d" "up -d" SOLUCOES=/alguma/pasta
ordem testar-com-solucao "guarda_prova.sh" "up -d" SOLUCOES=/alguma/pasta

# --- quem tinha a versao anterior: o app so mostra o aviso antes do git pull
#     se ele estiver num TITULO com "leia antes"
grep -qE '^#{1,6} .*[Ll]eia antes' README.md && ok "o aviso de atualizacao e um titulo que o app mostra" \
  || fal "o README precisa de um titulo com 'Leia antes' para o app avisar antes de atualizar"

# --- "make atualizar" apaga o transacional: a nota de atualizacao tem de dizer
#     para quem vem da versao anterior nao usa-lo no lugar do git pull
awk '/^### .*[Ll]eia antes/{s=1;print;next} s && /^#{1,3} /{exit} s' README.md | tr '\n' ' ' \
  | grep -qE 'não com +`make atualizar`' && ok "a nota manda atualizar por git pull, e nao por make atualizar" \
  || fal "a nota precisa dizer para nao atualizar com make atualizar"

echo
[ "$falhas" -eq 0 ] || { echo "  testar_guardas: REPROVADO ($falhas)"; exit 1; }
echo "  testar_guardas: aprovado"
