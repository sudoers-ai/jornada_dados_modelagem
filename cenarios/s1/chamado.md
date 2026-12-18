# O ETL para toda noite no mesmo ponto

**De:** Diego, da Engenharia de Dados

> Há três noites a carga do DW (`make etl`) para no mesmo lugar, e o painel da diretoria
> amanhece com os números de anteontem. De manhã eu rodo de novo, e ela para no mesmo ponto.
> Não dá para ficar sem carga por causa de um registro: quero o ETL terminando toda noite, o
> que estiver ruim separado numa quarentena para o time do sistema de pedidos corrigir, e todo
> o resto entrando. E não mexa no transacional: o sistema de pedidos não é nosso.

**Está resolvido quando:** o `make etl` vai até o fim, o item ruim fica na tabela `chamados.quarentena` do DW (uma linha por item, com o motivo), nenhum item bom fica de fora da `fato_pedidos`, e um item ruim novo, do mesmo tipo, também vai para a quarentena sem parar a carga.

## Como resolver

1. Rode `make etl` e veja em que passo ele para, e com que erro.
2. Ache o registro no transacional (`make psql-oltp`) e entenda por que ele derruba o passo.
3. Mude o ETL (os arquivos de `etl/sql/`): o que não pode entrar vai para a tabela
   `chamados.quarentena` do DW, com pelo menos as colunas `id_pedido`, `id_produto` e
   `motivo`, e o resto é carregado. Rodar o ETL de novo não pode repetir a linha na quarentena.
4. Rode `make etl` até o fim e confira: `make conferir c=s1`

A conferência cria um pedido ruim de teste, roda o ETL duas vezes (leva um pouco mais) e apaga
o pedido de teste no fim. Enquanto o item ruim estiver na quarentena, o `make validar` e o
`make conferir e=7` apontam a diferença de um item na `fato_pedidos`, na contagem e no
faturamento: é ele, e a diferença some com o `make cenario c=0`.

O passo do ETL que você mudar é uma mudança local: para atualizar o repositório depois, use
`git stash && git pull && git stash pop`.
