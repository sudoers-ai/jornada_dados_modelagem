-- ==========================================================================
-- Chamado s3: a replica de pedidos do BI (DBA do transacional)
--
-- Este arquivo e a carga da replica chamados.pedidos, que roda toda noite.
-- Mude AQUI e rode:
--     make sql-dw f=chamados/s3.sql
-- Depois confira:
--     make conferir c=s3
-- O original fica em cenarios/s3/consulta.sql.
--
-- Ele le o transacional pelo schema oltp (a ponte do passo 00 do ETL).
-- ==========================================================================
CREATE TABLE IF NOT EXISTS chamados.pedidos AS
SELECT * FROM oltp.pedidos WITH NO DATA;

-- apaga tudo...
TRUNCATE chamados.pedidos;

-- ...e copia tudo de novo
INSERT INTO chamados.pedidos
SELECT * FROM oltp.pedidos;
