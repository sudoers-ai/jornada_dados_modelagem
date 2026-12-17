**Dica 1: onde olhar.** Meça antes de mexer. No `make psql-oltp`, ligue o `\timing` e rode
`SELECT count(*) FROM` cada uma das quatro views. Achou a lenta? Rode `EXPLAIN` nela e leia o
plano de baixo para cima: qual tabela ela lê, e quantas vezes?
