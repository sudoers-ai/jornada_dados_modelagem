# O cliente mudou de cidade, e as vendas antigas foram junto

**De:** Eduardo, da Diretoria Comercial

> No relatório de vendas por cidade (a view `chamados.vendas_por_cidade`, no DW), as compras
> que a **Lívia Montenegro** fez quando morava em **Campinas (SP)** agora aparecem em
> **Recife (PE)**. Ela se mudou há mais ou menos um mês, e o cadastro registrou a mudança como
> sempre, pela rotina `chamados.mudar_endereco` do transacional. O passado não pode mudar:
> as vendas de Campinas são da equipe de Campinas. E isso não pode se repetir com o próximo
> cliente que se mudar.
>
> O endereço antigo dela, se precisar: Rua Barão de Jaguara, 1200, Campinas (SP), CEP 13015-002.

**Está resolvido quando:** a Lívia tem duas versões no DW (Campinas até a mudança, Recife depois), cada compra aponta para a versão do dia em que foi feita, os pedidos dela apontam para o endereço onde foram entregues, uma mudança nova não apaga mais a história, e o resto do DW continua fechando com o transacional.

## Como resolver

1. Veja o problema no DW (`make psql-dw`):
   `SELECT * FROM chamados.vendas_por_cidade WHERE cidade IN ('Campinas', 'Recife') ORDER BY mes;`
2. Investigue nos dois bancos (`make psql-oltp` e `make psql-dw`). A rotina do cadastro está em
   `chamados/p1.sql`: se mudar, rode `make sql-oltp f=chamados/p1.sql`.
3. Conserte o que for preciso no transacional e no DW.
4. Confira: `make conferir c=p1`

Não apague a Lívia nem os pedidos dela. E não refaça o DW do zero (`make reset-dw`): em
produção, a carga completa leva a noite toda. O conserto é com o DW no ar.
