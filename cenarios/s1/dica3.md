**Dica 3: como resolver.** No começo do passo 09: crie a quarentena uma vez
(`CREATE SCHEMA IF NOT EXISTS chamados` e `CREATE TABLE IF NOT EXISTS chamados.quarentena`, com
chave em `(id_pedido, id_produto)`); grave nela os itens de `stg.itens_pedidos` com `qtde <= 0` e
um motivo, com `ON CONFLICT DO NOTHING` para não repetir; e, no `USING` do `MERGE`, deixe esses
itens de fora (uma condição a mais no `JOIN` dos itens). Não corrija o item no transacional: a
conferência cria outro igual. Depois: `make etl` e `make conferir c=s1`.
