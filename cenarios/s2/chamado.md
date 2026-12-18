# A transportadora reajustou, e o custo antigo sumiu

**De:** Ricardo, da Logística

> A Barato Fretes reajustou a tabela, e o cadastro foi atualizado. Depois da carga, o nosso
> relatório de custo de frete (a view `chamados.custo_frete_mensal`, no DW) passou a dizer
> que ela cobrou bem abaixo da tabela o semestre inteiro. Não cobrou: a tabela é que mudou
> agora, e o relatório reescreveu o passado com o preço novo. O preço antigo sumiu do DW.
> Quero cada mês com o preço que valia no dia em que o caminhão saiu, e que o próximo
> reajuste, de qualquer transportadora, não apague mais nada.

**Está resolvido quando:** na `chamados.custo_frete_mensal`, o frete previsto de cada mês usa o custo por kg que valia na saída do caminhão (o antigo antes do reajuste, o novo depois), os outros números do relatório não mudam, um reajuste novo de outra transportadora vale só dali para a frente, e o modelo do DW continua o do contrato.

## Como resolver

1. Veja o relatório (`make psql-dw`):
   `SELECT * FROM chamados.custo_frete_mensal WHERE transportadora = 'Barato Fretes' ORDER BY mes;`
2. Investigue nos dois bancos: quando foi o reajuste, e qual era o preço antes dele.
3. A carga do relatório é o `chamados/s2.sql`, que roda toda noite depois do `make etl`. Mude
   esse arquivo (onde o custo fica guardado, como ele é carregado e a view) e rode
   `make sql-dw f=chamados/s2.sql`.
4. Confira: `make conferir c=s2`

Não desfaça o reajuste no transacional: ele é de verdade. A `dim_transportadora` segue o modelo
do DW (`modelagem/dbml/04_dw_evoluido.dbml`), e mudar a estrutura dela faz o `make etl` parar.
A conferência roda o `chamados/s2.sql` com um reajuste de teste, numa transação desfeita no fim:
por isso o arquivo não pode ter `BEGIN` nem `COMMIT`.
