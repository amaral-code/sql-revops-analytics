-- Pergunta: o pipeline aberto é suficiente para manter o ritmo de vendas?
-- Por que importa: cobertura é o primeiro número que a diretoria pede no
-- fechamento do trimestre. A regra de bolso é ter 3 vezes a meta em pipeline.
-- Definições: cobertura = pipeline aberto ÷ valor ganho por trimestre (média
-- dos últimos 12 meses). Ponderado = cada oportunidade vezes a chance histórica
-- de ganhar a partir da etapa em que está.
-- Técnica: probabilidade por etapa a partir do histórico, ROLLUP para o total.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
etapas (etapa, ordem) AS (
    VALUES ('Qualificação', 1), ('Descoberta', 2), ('Proposta', 3), ('Negociação', 4)
),
chance AS (
    -- entre as fechadas que passaram pela etapa, quantas foram ganhas
    SELECT h.stage AS etapa, AVG((o.stage = 'Fechada Ganha')::int) AS p_ganhar
    FROM opportunity_stage_history AS h
    JOIN opportunities AS o USING (opportunity_id)
    WHERE o.closed_date IS NOT NULL
    GROUP BY h.stage
),
ritmo AS (
    SELECT SUM(o.amount) / 4 AS ganho_por_trimestre
    FROM opportunities AS o
    CROSS JOIN corte AS c
    WHERE o.stage = 'Fechada Ganha' AND o.closed_date > c.dia - INTERVAL '12 months'
)
SELECT
    COALESCE(e.etapa, 'Total')                                          AS etapa,
    COUNT(*)                                                            AS abertas,
    ROUND(SUM(o.amount))                                                AS pipeline,
    -- na linha Total, a média ponderada pelo valor de cada oportunidade
    ROUND(100 * SUM(o.amount * ch.p_ganhar) / SUM(o.amount), 1)         AS chance_de_ganhar_pct,
    ROUND(SUM(o.amount * ch.p_ganhar))                                  AS pipeline_ponderado,
    ROUND(SUM(o.amount) / MAX(r.ganho_por_trimestre), 2)                AS cobertura,
    ROUND(SUM(o.amount * ch.p_ganhar) / MAX(r.ganho_por_trimestre), 2)  AS cobertura_ponderada
FROM opportunities AS o
JOIN etapas AS e ON e.etapa = o.stage
JOIN chance AS ch ON ch.etapa = o.stage
CROSS JOIN ritmo AS r
WHERE o.closed_date IS NULL
GROUP BY ROLLUP ((e.ordem, e.etapa))
ORDER BY e.ordem NULLS LAST;
