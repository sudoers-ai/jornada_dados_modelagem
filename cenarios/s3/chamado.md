# A carga copia tudo, todo dia

**De:** Diego, da Engenharia de Dados

> A réplica de pedidos do time de BI (a tabela `chamados.pedidos`, no DW) é refeita do zero
> toda noite pelo `chamados/s3.sql`: ele apaga tudo e copia de novo todos os pedidos do
> transacional, mesmo quando quase nada mudou. Hoje são alguns milhares; no fim do ano serão
> milhões, e essa cópia já pesa no banco de vendas. Quero que a carga traga só o que mudou desde
> a última vez: os pedidos novos e os que mudaram (de situação, por exemplo).

**Está resolvido quando:** rodando a carga duas vezes seguidas, a segunda não traz nenhuma linha do transacional e não grava nada na réplica; um pedido novo e um pedido que mudou de situação chegam na carga seguinte; e a réplica continua igual ao transacional.

## Como resolver

1. Leia o `chamados/s3.sql` e rode a carga para ver o que ela faz: `make sql-dw f=chamados/s3.sql`
2. Investigue no transacional (`make psql-oltp`) como saber quando um pedido nasceu ou mudou.
3. Reescreva o `chamados/s3.sql` para trazer só o que mudou, e rode de novo.
4. Confira: `make conferir c=s3`

Pedido não se apaga no transacional (cancelado é uma situação): a réplica não precisa tratar
exclusão. A conferência roda a sua carga quatro vezes, cria um pedido de teste, muda a situação
de outro e, no fim, desfaz os dois. Com o streaming ligado, desligue antes: `make streaming-parar`.
