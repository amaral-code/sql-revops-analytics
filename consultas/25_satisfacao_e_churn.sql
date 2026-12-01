-- Pergunta: que tipo de ticket deixa o cliente mais insatisfeito, e a insatisfação antecede o cancelamento?
-- Por que importa: aponta o que corrigir no produto e confirma se CSAT
-- serve como alerta de churn.
-- Técnica: ROLLUP para o total, FILTER para comparar quem cancelou com quem
-- ficou na mesma linha.
WITH cancelados AS (
    SELECT DISTINCT account_id
    FROM subscriptions
    WHERE status = 'cancelada'
)
SELECT
    COALESCE(t.category, 'todas')                                              AS categoria,
    COUNT(*)                                                                   AS tickets,
    ROUND(100.0 * COUNT(t.csat) / NULLIF(COUNT(*) FILTER (WHERE t.status = 'resolvido'), 0), 1) AS responderam_pct,
    ROUND(AVG(t.csat), 2)                                                      AS csat_medio,
    ROUND(100.0 * AVG((t.csat <= 2)::int), 1)                                  AS insatisfeitos_pct,
    ROUND(AVG(t.csat) FILTER (WHERE c.account_id IS NULL), 2)                  AS csat_de_quem_ficou,
    ROUND(AVG(t.csat) FILTER (WHERE c.account_id IS NOT NULL), 2)              AS csat_de_quem_cancelou
FROM tickets AS t
LEFT JOIN cancelados AS c USING (account_id)
GROUP BY ROLLUP (t.category)
ORDER BY GROUPING(t.category), csat_medio;
