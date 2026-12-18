**Dica 3: como resolver.** No `chamados/s2.sql`: (1) uma tabela de vigência, criada uma vez,
com `id_transportadora`, `custo_por_kg`, `dt_inicio` e `dt_fim`; (2) a carga dela a partir da
`stg.transportadoras`: se o custo mudou, feche a versão aberta no `updated_at` da origem e abra
uma nova dali em diante, e quem ainda não tem versão ganha uma desde `1900-01-01`; (3) a view
junta a fato com a versão em que `f.dt_saida >= dt_inicio AND f.dt_saida < coalesce(dt_fim, 'infinity')`.
A Barato Fretes já perdeu o passado: grave a versão antiga dela (o preço de antes, até o reajuste).
Depois: `make sql-dw f=chamados/s2.sql` e `make conferir c=s2`.
