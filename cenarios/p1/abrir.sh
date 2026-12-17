# p1: a Livia (cliente nova, 8 compras), a mudanca para Recife registrada pela rotina do
# cadastro (que reescreve o endereco) e a dimensao alterada a mao, sem versao nova
precisa_no_ar postgres_oltp postgres_dw
dw_carregado || recusa "Este chamado vem depois da etapa 7: o DW novo, carregado pelo ETL (make etl). Confira com: make conferir e=7"
P1_SEM_CARGA=1; . cenarios/p1/desfazer.sh; unset P1_SEM_CARGA      # o que ficou de uma abertura anterior
echo -e "  ${C}Preparando a cliente e carregando o DW duas vezes, com o mesmo ETL do make etl (leva alguns segundos)...${F}"
oltp "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
dw "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
sql_oltp cenarios/p1/consulta.sql >/dev/null || recusa "Não consegui criar a rotina chamados.mudar_endereco."
# antes da mudanca: a Livia em Campinas, cinco compras, e a carga da noite
cat cenarios/p1/pedido.sql cenarios/p1/antes.sql | oltp_sessao >/dev/null || recusa "Não consegui cadastrar a cliente do chamado."
carga_dw || recusa "O ETL não rodou até o fim. Rode make etl, veja o erro e abra o chamado de novo."
# a mudanca, pela rotina do cadastro, mais tres compras em Recife, e a carga da noite
cat cenarios/p1/pedido.sql cenarios/p1/depois.sql | oltp_sessao >/dev/null || recusa "Não consegui registrar a mudança da cliente."
carga_dw || recusa "O ETL não rodou até o fim. Rode make etl, veja o erro e abra o chamado de novo."
p=$(oltp "SELECT id FROM public.pessoas WHERE nome = 'Lívia Montenegro' AND dt_nasc = DATE '1993-05-21'")
[ -n "$p" ] || recusa "Não achei a cliente do chamado no transacional."
# o painel nao mostrava Recife, e alguem "corrigiu" a dimensao direto no DW
dw "UPDATE public.dim_pessoas SET cidade = 'Recife', uf = 'PE' WHERE id = $p" >/dev/null
sql_dw cenarios/p1/relatorio.sql >/dev/null || recusa "Não consegui criar a view chamados.vendas_por_cidade."
echo "$p" > "$ESTADO/p1.pessoa"
oltp "SELECT updated_at FROM public.enderecos WHERE id_pessoa = $p" > "$ESTADO/p1.mudanca"
dw "SELECT 'public.dim_pessoas'::regclass::oid || ' ' || 'public.fato_pedidos'::regclass::oid" > "$ESTADO/p1.dw"
