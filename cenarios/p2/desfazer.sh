# p2: apaga o relatorio e as tentativas extras (a fato que o aluno criou fica: e trabalho dele)
dw "DROP VIEW IF EXISTS chamados.recusa_por_forma" >/dev/null
if [ -f "$ESTADO/p2.ids" ]; then
  lista=$(tr -s ' ' ',' < "$ESTADO/p2.ids" | sed 's/^,*//; s/,*$//')
  [ -n "$lista" ] && oltp "DELETE FROM public.pagamentos WHERE id IN ($lista)" >/dev/null
fi
rm -f "$ESTADO/p2.ids"
true
