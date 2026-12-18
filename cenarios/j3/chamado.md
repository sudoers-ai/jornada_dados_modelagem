# Entrou um pedido com status "banana"

**De:** Carla, do Atendimento

> Apareceu no painel um pedido com status **banana**. O cliente pagou: o atendente
> digitou errado, e o certo é **pago**. Corrija esse pedido. E não pode acontecer de
> novo: o banco precisa **recusar** um status que não existe. Os que existem são:
> criado, pago, separado, enviado, entregue, cancelado e devolvido.

**Está resolvido quando:** o pedido está como pago, nenhum pedido tem status inventado, o banco recusa um status que não existe e continua aceitando os 7 que existem.

## Como resolver

1. Ache o pedido (`make psql-oltp`): `SELECT id, status FROM pedidos WHERE status = 'banana';`
2. Escreva no `chamados/j3.sql` a correção do pedido e a regra que limita os status, e salve.
3. Rode: `make sql-oltp f=chamados/j3.sql`
4. Confira: `make conferir c=j3`

Não apague o pedido: ele é de verdade.

<!-- videos:inicio -->
## 💡 Dica de apoio (grátis)

Esta dica é grátis: o material explica o conceito por trás do chamado, não a resposta.

- [Qualidade de Dados  Negócio Define, Você Executa!](https://www.youtube.com/shorts/Hg0D4-jEIWA) — corte rápido
<!-- videos:fim -->
