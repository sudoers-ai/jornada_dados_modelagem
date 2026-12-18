# s1: apaga um pedido criado pelo chamado (o do parceiro, ou o de teste da conferencia) nos dois bancos
s1_apagar() {   # apaga um pedido criado pelo chamado (o do parceiro ou o de teste da conferencia)
  oltp "DELETE FROM public.carga_pedidos WHERE id_pedido = $1; DELETE FROM public.status_pedidos WHERE id_pedido = $1;
        DELETE FROM public.pagamentos WHERE id_pedido = $1; DELETE FROM public.auditoria_pedidos WHERE id_pedido = $1;
        DELETE FROM public.itens_pedidos WHERE id_pedido = $1; DELETE FROM public.pedidos WHERE id = $1" >/dev/null
  dw "DELETE FROM public.fato_pedidos WHERE id_pedido = $1; DELETE FROM public.fato_ciclo_pedido WHERE id_pedido = $1;
      DELETE FROM public.fato_entregas WHERE id_pedido = $1" >/dev/null
  [ "$(dw "SELECT to_regclass('chamados.quarentena') IS NOT NULL")" != t ] \
    || dw "DELETE FROM chamados.quarentena WHERE id_pedido::text = '$1'" >/dev/null
  return 0
}
