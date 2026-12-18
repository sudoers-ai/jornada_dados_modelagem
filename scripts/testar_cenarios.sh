#!/usr/bin/env bash
# ==========================================================================
# (manutencao) testa os chamados do dia a dia, do jeito que o aluno faria:
#
#   make testar-cenarios            abre, reprova, pede as 3 dicas e desfaz cada chamado
#   make testar-cenarios s=PASTA    e tambem roda PASTA/<c>.sh (a solucao) e confere que passa
#
# Com s=PASTA, cada PASTA/<c>.errada*.sh (uma solucao errada ou pela metade) roda
# antes da certa e precisa ser RECUSADA; depois de cada uma, o chamado e aberto
# de novo (e roda PASTA/<c>.limpar.sh, se existir).
#
# As solucoes NAO ficam neste repositorio, que e publico. O estado do aluno
# (.cenarios/ e chamados/) e guardado antes e devolvido no fim. Como mexe no que e do
# aluno, so roda com CI=true ou SIM=1 (scripts/guarda_prova.sh). Os do Junior
# pedem a etapa 3 feita (o transacional evoluido e o make historico); os do
# Pleno e os do Senior, a etapa 7 (o DW novo, carregado pelo make etl).
# ==========================================================================
set -uo pipefail
cd "$(dirname "$0")/.."
S="${1:-}"
if [ -n "$S" ]; then   # pasta de solucoes que nao existe: para aqui, nao diz "testados"
  S=$(cd "$S" 2>/dev/null && pwd) || { echo "  ❌ A pasta de soluções não existe: $1"; exit 1; }
fi
bash scripts/guarda_prova.sh || exit 1   # abaixo ele esvazia .cenarios/ e chamados/: so com CI=true ou SIM=1
guarda=$(mktemp -d)
for x in .cenarios chamados; do [ -e "$x" ] && cp -a "$x" "$guarda/"; done
falhas=0
fal() { echo "  ❌ $*"; falhas=$((falhas + 1)); }
ultima() { sed 's/\x1b\[[0-9;]*m//g' | grep -v '^make' | grep -v '^\s*$' | tail -1; }

bash scripts/cenario.sh abrir 0 >/dev/null
for c in j1 j2 j3 p1 p2 p3 s1 s2 s3; do
  [ -d "cenarios/$c" ] || continue
  for f in chamado.md dica1.md dica2.md dica3.md abrir.sh desfazer.sh conferir.sh; do
    [ -f "cenarios/$c/$f" ] || fal "$c: falta cenarios/$c/$f"
  done
  grep -q '^\*\*De:\*\*' "cenarios/$c/chamado.md" || fal "$c: o chamado.md não tem **De:**"
  bash scripts/cenario.sh conferir "$c" >/dev/null 2>&1 && fal "$c: a conferência passou com o chamado fechado"
  if ! saida=$(bash scripts/cenario.sh abrir "$c" 2>&1); then fal "$c: não abriu: $(echo "$saida" | ultima)"; continue; fi
  if saida=$(bash scripts/cenario.sh conferir "$c" 2>&1); then fal "$c: a conferência passou sem resolver"
  else echo "  ✅ $c reprova o problema: $(echo "$saida" | ultima)"; fi
  for n in 1 2 3; do bash scripts/cenario.sh dica "$c" >/dev/null || fal "$c: make dica falhou na dica $n"; done
  if [ -n "$S" ]; then
    if [ ! -f "$S/$c.sh" ]; then fal "$c: sem solução em $S/$c.sh"; continue; fi
    for e in "$S/$c".errada*.sh; do
      [ -f "$e" ] || continue
      n=$(basename "$e" .sh)
      ( . "$e" )
      if saida=$(bash scripts/cenario.sh conferir "$c" 2>&1); then fal "$c: a conferência aprovou a solução errada $n"
      else echo "  ✅ $c recusa $n: $(echo "$saida" | ultima)"; fi
      [ -f "$S/$c.limpar.sh" ] && ( . "$S/$c.limpar.sh" )
      if ! saida=$(bash scripts/cenario.sh abrir "$c" 2>&1); then fal "$c: não reabriu depois de $n: $(echo "$saida" | ultima)"; continue 2; fi
    done
    ( . "$S/$c.sh" )
    if saida=$(bash scripts/cenario.sh conferir "$c" 2>&1); then echo "  ✅ $c aprova a solução"
    else fal "$c: a solução não passou: $(echo "$saida" | ultima)"; fi
    [ -f "$S/$c.limpar.sh" ] && ( . "$S/$c.limpar.sh" )   # o que a solucao deixou e impediria reabrir
  fi
done
bash scripts/cenario.sh abrir 0 >/dev/null

rm -rf .cenarios chamados
cp -a "$guarda/." . 2>/dev/null
rm -rf "$guarda"
echo
if [ "$falhas" -gt 0 ]; then echo "❌ $falhas problema(s) nos chamados."; exit 1; fi
echo "✅ chamados testados${S:+ com as soluções}."
