**Dica 2: o que está errado.** O passo 08 só cria uma versão quando aparece um endereço **novo**
(um `id_endereco` que a dimensão ainda não tem). A rotina `chamados.mudar_endereco` não cria
endereço: ela reescreve o que existe. O transacional perdeu Campinas (até os pedidos antigos passaram
a "ter sido entregues" em Recife), o ETL não viu mudança nenhuma, e alguém ainda trocou a cidade
direto na dimensão. São três lugares para consertar: a rotina, os dados da Lívia no transacional e a
dimensão com as fatos no DW.
