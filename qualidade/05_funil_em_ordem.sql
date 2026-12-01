-- Regra: a oportunidade anda para a frente no funil, uma etapa depois da outra,
-- sem pular etapa e sem voltar no tempo.
-- Etapa pulada distorce a conversão entre etapas (consulta 02).
-- Devolve cada passagem fora de ordem (esperado: nenhuma).
WITH ordem (etapa, n) AS (
    VALUES ('Qualificação', 1), ('Descoberta', 2), ('Proposta', 3), ('Negociação', 4),
           ('Fechada Ganha', 5), ('Fechada Perdida', 5)
),
passos AS (
    SELECT
        h.opportunity_id,
        h.stage,
        h.entered_date,
        o.n,
        LAG(o.n)            OVER (PARTITION BY h.opportunity_id ORDER BY h.entered_date) AS n_anterior,
        LAG(h.entered_date) OVER (PARTITION BY h.opportunity_id ORDER BY h.entered_date) AS data_anterior
    FROM opportunity_stage_history AS h
    JOIN ordem AS o ON o.etapa = h.stage
)
SELECT opportunity_id, stage, entered_date, n_anterior, data_anterior
FROM passos
WHERE (n_anterior IS NULL AND n <> 1)                          -- não começou na Qualificação
   OR (n_anterior IS NOT NULL AND n < 5 AND n <> n_anterior + 1) -- pulou etapa aberta
   OR entered_date <= data_anterior;                           -- voltou ou parou no tempo
