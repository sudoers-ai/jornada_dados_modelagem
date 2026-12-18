# s1: um pedido do parceiro com um item de quantidade zero, que derruba o passo 09 do ETL
precisa_no_ar postgres_oltp postgres_dw
dw_carregado || recusa "Este chamado vem depois da etapa 7: o DW novo, carregado pelo ETL (make etl). Confira com: make conferir e=7"
S1_SEM_CARGA=1; . cenarios/s1/desfazer.sh; unset S1_SEM_CARGA      # o que ficou de uma abertura anterior
id=$(oltp_sessao < cenarios/s1/pedido_ruim.sql)
[ -n "$id" ] || recusa "Não consegui cadastrar o pedido do parceiro no transacional."
echo "$id" > "$ESTADO/s1.pedido"
echo -e "  ${C}Rodando a carga da noite, o mesmo ETL do make etl (leva alguns segundos)...${F}"
carga_dw || true      # a carga da noite para no passo 09: e o problema do chamado
