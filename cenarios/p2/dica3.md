**Dica 3: como resolver.** Uma fato nova, `fato_pagamentos`, com o grão da **tentativa**: uma
linha por linha de `stg.pagamentos`. Leve o `id_pagamento` (único), o `id_pedido`, as chaves das
dimensões que já existem (o dia da tentativa na `dim_tempo`, a forma na `dim_forma_pagamento`, como
o passo 09 do ETL faz) e as medidas (`status`, `valor`, `parcelas`). Depois refaça a view sobre ela:
tentativas são as linhas, recusadas são as de `status = 'recusado'`, e a taxa é a divisão, em %.
