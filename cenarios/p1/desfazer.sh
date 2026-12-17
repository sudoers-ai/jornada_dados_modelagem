# p1: apaga a Livia dos dois bancos (pedidos, enderecos, versoes e fatos), a rotina e o
# relatorio, e roda a carga do DW para a staging e o agregado diario ficarem sem ela
p=$(cat "$ESTADO/p1.pessoa" 2>/dev/null)
[ -n "$p" ] || p=$(oltp "SELECT string_agg(id::text, ',') FROM public.pessoas WHERE nome = 'Lívia Montenegro' AND dt_nasc = DATE '1993-05-21'")
dw "DROP VIEW IF EXISTS chamados.vendas_por_cidade" >/dev/null
if [ -n "$p" ]; then
  ped=$(oltp "SELECT coalesce(string_agg(id::text, ','), '0') FROM public.pedidos WHERE id_pessoa IN ($p)")
  tr=$(oltp "SELECT coalesce(string_agg(DISTINCT id_transporte::text, ','), '0') FROM public.carga_pedidos WHERE id_pedido IN (${ped:-0})")
  dw "DELETE FROM public.fato_entregas WHERE id_pedido IN (${ped:-0});
      DELETE FROM public.fato_ciclo_pedido WHERE id_pedido IN (${ped:-0});
      DELETE FROM public.fato_pedidos WHERE id_pedido IN (${ped:-0}) OR sk_pessoa IN (SELECT sk_pessoa FROM public.dim_pessoas WHERE id IN ($p));
      DELETE FROM public.dim_pessoas WHERE id IN ($p)" >/dev/null
  oltp "DELETE FROM public.status_pedidos WHERE id_pedido IN (${ped:-0});
        DELETE FROM public.pagamentos WHERE id_pedido IN (${ped:-0});
        DELETE FROM public.auditoria_pedidos WHERE id_pedido IN (${ped:-0});
        DELETE FROM public.itens_pedidos WHERE id_pedido IN (${ped:-0});
        DELETE FROM public.carga_pedidos WHERE id_pedido IN (${ped:-0});
        DELETE FROM public.transportes t WHERE t.id IN (${tr:-0})
          AND NOT EXISTS (SELECT 1 FROM public.carga_pedidos c WHERE c.id_transporte = t.id);
        DELETE FROM public.pedidos WHERE id IN (${ped:-0});
        DELETE FROM public.enderecos WHERE id_pessoa IN ($p);
        DELETE FROM public.pessoas WHERE id IN ($p)" >/dev/null
fi
dw "DELETE FROM public.dim_dispositivo d WHERE d.device_id = 'd-p1livia0'
      AND NOT EXISTS (SELECT 1 FROM public.fato_pedidos f WHERE f.sk_dispositivo = d.sk_dispositivo)" >/dev/null
oltp "DELETE FROM public.dispositivos d WHERE d.device_id = 'd-p1livia0'
        AND NOT EXISTS (SELECT 1 FROM public.auditoria_pedidos a WHERE a.device_id = d.device_id)" >/dev/null
oltp "DO \$\$ DECLARE f regprocedure; BEGIN
        FOR f IN SELECT p.oid::regprocedure FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                 WHERE n.nspname = 'chamados' AND p.proname = 'mudar_endereco' LOOP
          EXECUTE 'DROP FUNCTION ' || f;
        END LOOP; END \$\$" >/dev/null
if [ -n "$p" ] && [ -z "${P1_SEM_CARGA:-}" ]; then
  carga_dw || echo -e "  ${A}⚠️  A carga do DW não rodou até o fim: rode make etl.${F}"
fi
rm -f "$ESTADO/p1.pessoa" "$ESTADO/p1.mudanca" "$ESTADO/p1.dw"
true
