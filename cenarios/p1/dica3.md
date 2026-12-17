**Dica 3: como resolver.** (1) A rotina: em vez de reescrever, tire o `is_principal` do endereço
atual e insira o novo (o streaming faz assim). (2) O transacional: devolva Campinas ao endereço antigo,
crie o de Recife com o `created_at` no dia da mudança (o `updated_at` do endereço guardou essa data)
e aponte para ele só os pedidos feitos depois. (3) O DW: o `make etl` cria a versão de Recife e fecha a
antiga, mas não corrige o que já existe. A versão antiga continua dizendo Recife, e as compras feitas
depois da mudança continuam apontando para ela nas três fatos que têm `sk_pessoa`
(`fato_pedidos`, `fato_ciclo_pedido` e `fato_entregas`). Corrija as duas coisas e confira.
