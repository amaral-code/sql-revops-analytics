-- Limpeza dos leads em SQL, como view: a regra mora num lugar só e sempre
-- reflete o dado bruto atual.
--
-- O que ela faz, na ordem:
--   1. E-mail em minúsculas e sem espaços nas pontas, que vira a chave de duplicidade.
--      "Espaço" aqui inclui tab, quebra de linha e o espaço não separável (U+00A0) de copiar e
--      colar: btrim só corta o espaço comum, e uma duplicata com tab no fim passava como lead novo.
--   2. Duplicata: mesmo e-mail normalizado; fica o registro de menor id, que
--      é o original (o cadastro refeito ganha id novo).
--   3. Telefone: só os dígitos, depois +55 com DDD, aceitando "(11) 9...", "11 9...", "011..." e
--      "+55 11 ...". Celular tem 9 dígitos depois do DDD, fixo tem 8: os dois valem.
--   4. Empresa: espaços das pontas e repetidos removidos.
--   5. Sinaliza o que não dá para corrigir sozinho: e-mail fora do formato,
--      empresa toda em maiúsculas ou minúsculas, setor vazio ou em branco.
CREATE OR REPLACE VIEW bruto.leads_limpos AS
WITH base AS (
    SELECT
        l.*,
        lower(regexp_replace(l.email, '^[\s\u00a0]+|[\s\u00a0]+$', '', 'g'))          AS email_normalizado,
        regexp_replace(regexp_replace(l.company, '^[\s\u00a0]+|[\s\u00a0]+$', '', 'g'),
                       '[\s\u00a0]+', ' ', 'g')                                       AS empresa_sem_espacos,
        NULLIF(regexp_replace(l.industry, '^[\s\u00a0]+|[\s\u00a0]+$', '', 'g'), '')  AS setor_limpo,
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
        -- DDD nunca começa com 0: o 0 do início é o da ligação de longa distância
        WHEN length(telefone_digitos) IN (12, 13) AND telefone_digitos LIKE '55%' THEN '+' || telefone_digitos
        WHEN length(telefone_digitos) IN (11, 12) AND telefone_digitos LIKE '0%'  THEN '+55' || substr(telefone_digitos, 2)
        WHEN length(telefone_digitos) IN (10, 11)                                 THEN '+55' || telefone_digitos
    END                                                                   AS telefone,
    company                                                               AS empresa_bruta,
    empresa_sem_espacos                                                   AS empresa,
    company IS DISTINCT FROM empresa_sem_espacos                          AS tinha_espacos,
    empresa_sem_espacos ~ '[[:alpha:]]'
      AND (empresa_sem_espacos = upper(empresa_sem_espacos)
           OR empresa_sem_espacos = lower(empresa_sem_espacos))           AS empresa_caixa_suspeita,
    setor_limpo                                                           AS setor,
    setor_limpo IS NULL                                                   AS setor_faltando
FROM marcado;
