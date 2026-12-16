**Dica 2: o que está errado.** Falta uma **regra** no banco. O PostgreSQL tem a `CHECK`,
uma condição que toda linha precisa cumprir. Mas ela não entra enquanto houver uma linha que
não cumpre: corrija o pedido **antes** de criar a regra.
