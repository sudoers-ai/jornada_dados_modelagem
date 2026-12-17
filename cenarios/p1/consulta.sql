-- ==========================================================================
-- Chamado p1: a rotina do cadastro que registra a mudanca de endereco
--
-- O cadastro chama esta rotina, no transacional, sempre que um cliente avisa
-- que mudou:
--     SELECT chamados.mudar_endereco(id_pessoa, logradouro, cidade, uf, cep);
-- Corrija AQUI e rode:
--     make sql-oltp f=chamados/p1.sql
-- Depois confira:
--     make conferir c=p1
-- O original fica em cenarios/p1/consulta.sql.
-- ==========================================================================
CREATE OR REPLACE FUNCTION chamados.mudar_endereco(p_id_pessoa  bigint,
                                                   p_logradouro text,
                                                   p_cidade     text,
                                                   p_uf         text,
                                                   p_cep        text)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    -- o endereco principal passa a ser o novo
    UPDATE public.enderecos
       SET logradouro = p_logradouro,
           cidade     = p_cidade,
           uf         = p_uf,
           cep        = p_cep
     WHERE id_pessoa = p_id_pessoa
       AND is_principal;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'a pessoa % nao tem endereco principal', p_id_pessoa;
    END IF;
END;
$$;
