# O painel leva uma eternidade para abrir

**De:** Rafael, da Logística

> Desde que a integração com as transportadoras entrou, o painel da Logística demora um
> tempão para abrir, e a equipe fica olhando para a tela. O painel são as quatro views
> `chamados.painel_*`, no transacional. O DBA olhou e disse que a tabela de rastreio tem
> índice, então não pode ser isso. Preciso que o painel abra em segundos, mostrando
> exatamente a mesma coisa.

**Está resolvido quando:** o painel abre em segundos, a consulta lenta acha o rastreio de cada pedido por um índice, o resultado é o mesmo, e o rastreio continua com todas as linhas.

## Como resolver

1. Veja o painel no transacional (`make psql-oltp`). As quatro consultas estão em `chamados/p3.sql`.
2. Descubra qual delas é a lenta, e por quê.
3. Conserte. Se mudar uma view, rode `make sql-oltp f=chamados/p3.sql`.
4. Confira: `make conferir c=p3`

Não apague eventos do rastreio: eles são de verdade. E as outras três views estão certas.
