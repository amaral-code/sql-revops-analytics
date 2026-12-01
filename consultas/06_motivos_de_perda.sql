-- Pergunta: por que perdemos negócios, e em que etapa cada motivo aparece?
-- Por que importa: perder por preço na Negociação pede ação diferente de
-- perder por falta de resposta na Qualificação.
-- Técnica: ARRAY_AGG ordenado para a última etapa, pivô com FILTER,
-- participação com SUM(COUNT(*)) OVER ().
WITH ordem (etapa, n) AS (
    VALUES ('Qualificação', 1), ('Descoberta', 2), ('Proposta', 3), ('Negociação', 4)
),
ultima_etapa AS (
    SELECT
        h.opportunity_id,
        (ARRAY_AGG(h.stage ORDER BY o.n DESC))[1] AS etapa
    FROM opportunity_stage_history AS h
    JOIN ordem AS o ON o.etapa = h.stage
    GROUP BY h.opportunity_id
)
SELECT
    op.loss_reason                                       AS motivo,
    COUNT(*)                                             AS perdidas,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)   AS do_total_pct,
    COUNT(*) FILTER (WHERE u.etapa = 'Qualificação')     AS qualificacao,
    COUNT(*) FILTER (WHERE u.etapa = 'Descoberta')       AS descoberta,
    COUNT(*) FILTER (WHERE u.etapa = 'Proposta')         AS proposta,
    COUNT(*) FILTER (WHERE u.etapa = 'Negociação')       AS negociacao
FROM opportunities AS op
JOIN ultima_etapa AS u USING (opportunity_id)
WHERE op.stage = 'Fechada Perdida'
GROUP BY op.loss_reason
ORDER BY perdidas DESC;
