-- Pergunta: empresas pequenas cancelam mais que as grandes?
-- Por que importa: define para qual porte vale montar um time de sucesso do cliente.
-- Técnica: PERCENTILE_CONT com FILTER, ordem de categoria com array_position.
-- Definição: churn mensal = cancelaram ÷ clientes-mês faturados no período.
WITH vida AS (
    SELECT account_id, COUNT(*) AS meses
    FROM invoices
    GROUP BY account_id
),
cancelados AS (
    SELECT DISTINCT account_id
    FROM subscriptions
    WHERE status = 'cancelada'
)
SELECT
    a.company_size                                                       AS porte,
    COUNT(*)                                                             AS clientes,
    COUNT(c.account_id)                                                  AS cancelaram,
    ROUND(100.0 * COUNT(c.account_id) / COUNT(*), 1)                     AS cancelaram_pct,
    ROUND(100.0 * COUNT(c.account_id) / SUM(v.meses), 2)                 AS churn_mensal_pct,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY v.meses)
        FILTER (WHERE c.account_id IS NOT NULL)                          AS mediana_meses_ate_cancelar
FROM vida AS v
JOIN accounts AS a USING (account_id)
LEFT JOIN cancelados AS c USING (account_id)
GROUP BY a.company_size
ORDER BY array_position(ARRAY['1-10', '11-50', '51-200', '201-1000', '1000+'], a.company_size);
