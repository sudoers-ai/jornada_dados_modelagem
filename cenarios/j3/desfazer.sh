# j3: apaga o pedido criado pelo chamado (a regra que o aluno criou fica)
if [ -f "$ESTADO/j3.pedido" ]; then
  id=$(cat "$ESTADO/j3.pedido")
  oltp "DELETE FROM public.status_pedidos WHERE id_pedido = $id; DELETE FROM public.itens_pedidos WHERE id_pedido = $id; DELETE FROM public.pedidos WHERE id = $id" >/dev/null
fi
rm -f "$ESTADO/j3.pedido"
