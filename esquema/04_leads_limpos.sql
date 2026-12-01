-- Limpeza dos leads em SQL, como view: a regra mora num lugar só e sempre
-- reflete o dado bruto atual.
--
-- O que ela faz, na ordem:
--   1. E-mail em minúsculas e sem espaços, que vira a chave de duplicidade.
--   2. Duplicata: mesmo e-mail normalizado; fica o registro de menor id, que
--      é o original (o cadastro refeito ganha id novo).
--   3. Telefone: só os dígitos, depois o formato +55DDNNNNNNNNN, aceitando
--      "(11) 9...", "11 9...", "011..." e "+55 11 ...".
--   4. Empresa: espaços das pontas e repetidos removidos.
--   5. Sinaliza o que não dá para corrigir sozinho: e-mail fora do formato,
--      empresa toda em maiúsculas ou minúsculas, setor vazio.
CREATE OR REPLACE VIEW bruto.leads_limpos AS
WITH base AS (
    SELECT
        l.*,
        lower(btrim(l.email))                                AS email_normalizado,
        regexp_replace(btrim(l.company), '\s+', ' ', 'g')    AS empresa_sem_espacos,
        regexp_replace(l.phone, '\D', '', 'g')               AS telefone_digitos
    FROM bruto.leads AS l
),
marcado AS (
    SELECT
        base.*,
        FIRST_VALUE(lead_id) OVER (PARTITION BY email_normalizado ORDER BY lead_id) AS primeiro_id
    FROM base
)
SELECT
    lead_id,
    NULLIF(primeiro_id, lead_id)                                          AS duplicado_de,
    email_normalizado                                                     AS email,
    email_normalizado ~ '^[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$' AS email_valido,
    phone                                                                 AS telefone_bruto,
    CASE
        WHEN length(telefone_digitos) = 13 AND telefone_digitos LIKE '55%' THEN '+' || telefone_digitos
        WHEN length(telefone_digitos) = 12 AND telefone_digitos LIKE '0%'  THEN '+55' || substr(telefone_digitos, 2)
        WHEN length(telefone_digitos) = 11                                 THEN '+55' || telefone_digitos
    END                                                                   AS telefone,
    company                                                               AS empresa_bruta,
    empresa_sem_espacos                                                   AS empresa,
    company IS DISTINCT FROM empresa_sem_espacos                          AS tinha_espacos,
    empresa_sem_espacos ~ '[[:alpha:]]'
      AND (empresa_sem_espacos = upper(empresa_sem_espacos)
           OR empresa_sem_espacos = lower(empresa_sem_espacos))           AS empresa_caixa_suspeita,
    industry                                                              AS setor,
    industry IS NULL                                                      AS setor_faltando
FROM marcado;
