-- Pergunta: onde as oportunidades se perdem no funil, e quanto tempo ficam em cada etapa?
-- Por que importa: mostra a etapa que mais trava receita e onde treinar o time.
-- Técnica: VALUES para ordenar etapas, LEAD para a data de saída da etapa,
-- PERCENTILE_CONT, FIRST_VALUE e LAG.
WITH etapas (etapa, ordem) AS (
    VALUES ('Qualificação', 1), ('Descoberta', 2), ('Proposta', 3),
           ('Negociação', 4), ('Fechada Ganha', 5)
),
passagens AS (
    -- a saída de uma etapa é a entrada da seguinte, inclusive "Fechada Perdida"
    SELECT
        stage,
        entered_date,
        LEAD(entered_date) OVER (PARTITION BY opportunity_id ORDER BY entered_date) AS saida
    FROM opportunity_stage_history
),
por_etapa AS (
    SELECT
        e.etapa,
        e.ordem,
        COUNT(p.stage)                                                        AS chegaram,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY p.saida - p.entered_date) AS mediana_dias
    FROM etapas AS e
    LEFT JOIN passagens AS p ON p.stage = e.etapa
    GROUP BY e.etapa, e.ordem
)
SELECT
    etapa,
    chegaram,
    ROUND(100.0 * chegaram / FIRST_VALUE(chegaram) OVER (ORDER BY ordem), 1) AS da_primeira_pct,
    ROUND(100.0 * chegaram / LAG(chegaram) OVER (ORDER BY ordem), 1)         AS da_anterior_pct,
    mediana_dias                                                             AS mediana_dias_na_etapa
FROM por_etapa
ORDER BY ordem;
