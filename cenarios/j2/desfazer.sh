# j2: apaga a view e os tres clientes novos (se ainda nao compraram)
oltp "DROP VIEW IF EXISTS chamados.clientes_compras" >/dev/null
if [ -f "$ESTADO/j2.ids" ]; then
  for id in $(cat "$ESTADO/j2.ids"); do
    oltp "DELETE FROM public.pessoas WHERE id = $id AND NOT EXISTS (SELECT 1 FROM public.pedidos WHERE id_pessoa = $id)" >/dev/null
  done
fi
rm -f "$ESTADO/j2.ids"
