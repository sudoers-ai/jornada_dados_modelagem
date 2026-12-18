**Dica 3: como resolver.** No `chamados/s3.sql`, tire o `TRUNCATE`; dê à réplica uma chave
(`ALTER TABLE chamados.pedidos ADD PRIMARY KEY (id)`, uma vez só); e troque a cópia por um
`INSERT INTO chamados.pedidos SELECT * FROM oltp.pedidos WHERE updated_at > (o maior updated_at
da réplica) ON CONFLICT (id) DO UPDATE SET ...` com todas as colunas. O filtro vai até o
transacional: só as linhas novas atravessam. Rode duas vezes e veja a segunda não trazer nada.
Depois: `make conferir c=s3`.

O que você monta tem nome: uma réplica de pedidos atualizada aos poucos é, na
prática, um ODS (*Operational Data Store*) de pedidos.
