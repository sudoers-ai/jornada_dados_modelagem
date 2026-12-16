# j1: a view que soma o total do pedido uma vez por item
precisa_no_ar postgres_oltp
historico_carregado || recusa "Este chamado vem depois da etapa 3: o transacional evoluído e o histórico de pedidos (make historico). Confira com: make conferir e=3"
oltp "CREATE SCHEMA IF NOT EXISTS chamados" >/dev/null
sql_oltp chamados/j1.sql >/dev/null || recusa "Não consegui criar a view chamados.faturamento_mensal."
