**Dica 1: por onde começar.** O relatório junta a fato com a `dim_transportadora`, que guarda
**um** custo por transportadora, o de hoje: o passo 05 do ETL sobrescreve (SCD tipo 1). Para o
passado não mudar, o custo precisa ter **data de validade**, como as versões da `dim_pessoas`
no passo 08. Antes de mudar qualquer coisa, descubra o que se perdeu.
