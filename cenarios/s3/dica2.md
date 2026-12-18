**Dica 2: onde está.** Toda tabela do transacional tem `created_at` e `updated_at`, e um
gatilho (`\d pedidos` no `make psql-oltp`) carimba o `updated_at` a cada `UPDATE`. O `id` e o
`created_at` só pegam pedido novo: a mudança de situação passaria batido. A marca d'água é o maior
`updated_at` que já está na réplica (ou numa tabela de controle sua).
