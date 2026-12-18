# s3: apaga a replica (o arquivo chamados/s3.sql e as tabelas de controle que o aluno criou ficam)
dw "DROP TABLE IF EXISTS chamados.pedidos" >/dev/null
true
