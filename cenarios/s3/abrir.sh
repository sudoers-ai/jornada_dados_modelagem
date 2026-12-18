# s3: a replica de pedidos do BI, refeita do zero a cada carga
precisa_no_ar postgres_oltp postgres_dw
dw_carregado || recusa "Este chamado vem depois da etapa 7: o DW novo, carregado pelo ETL (make etl). Confira com: make conferir e=7"
. cenarios/s3/desfazer.sh                                      # o que ficou de uma abertura anterior
. cenarios/s3/ponte.sh
s3_ponte || recusa "Não consegui ligar o DW ao transacional (o passo 00 do ETL). Rode make etl-passo p=00 e veja o erro."
dw "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
sql_dw chamados/s3.sql >/dev/null || recusa "Não consegui criar a réplica chamados.pedidos."
