**Dica 3: como resolver.** Duas linhas no `chamados/j3.sql`:

```sql
UPDATE public.pedidos SET status = 'pago' WHERE status = 'banana';
ALTER TABLE public.pedidos ADD CONSTRAINT ck_pedidos_status
  CHECK (status IN ('criado', 'pago', 'separado', 'enviado', 'entregue', 'cancelado', 'devolvido'));
```

Depois: `make sql-oltp f=chamados/j3.sql` e `make conferir c=j3`.
