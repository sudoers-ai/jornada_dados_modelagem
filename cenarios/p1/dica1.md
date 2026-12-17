**Dica 1: onde olhar.** Compare a Lívia nos dois bancos: quantas linhas ela tem na `dim_pessoas`
do DW, e quantos endereços na `enderecos` do transacional? Olhe as datas (`created_at`,
`updated_at`) e para onde os pedidos dela apontam. Depois releia o passo 08 do ETL
(`etl/sql/08_dim_pessoas.sql`): o que faz ele criar uma versão nova de uma pessoa?
