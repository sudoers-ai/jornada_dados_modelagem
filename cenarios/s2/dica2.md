**Dica 2: onde estão as respostas.** A hora do reajuste está no cadastro:
`SELECT id, nome, custo_por_kg, updated_at FROM transportadoras;` (`make psql-oltp`). O preço antigo
sumiu do cadastro, mas cada caminhão foi cobrado com ele: divida o `valor_frete` de `transportes`
pelo peso em kg e veja qual custo se repete (o frete mínimo distorce os caminhões leves). E o
contrato não deixa a `dim_transportadora` ter duas linhas da mesma transportadora: o histórico
precisa de uma tabela sua, no schema `chamados`.
