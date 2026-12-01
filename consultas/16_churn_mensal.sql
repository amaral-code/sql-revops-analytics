-- Pergunta: que fração dos clientes cancela a cada mês, e a taxa está subindo?
-- Por que importa: churn de 2% ao mês parece pouco, mas é perder um quarto
-- da base em um ano.
-- Técnica: base do mês anterior com LAG, LEFT JOIN para meses sem
-- cancelamento, média móvel de 3 meses.
-- Definição: cancelaram no mês ÷ clientes faturados no mês anterior.
WITH ativos AS (
    SELECT date_trunc('month', invoice_date)::date AS mes, COUNT(*) AS clientes
    FROM invoices
    GROUP BY 1
),
cancelados AS (
    SELECT date_trunc('month', end_date)::date AS mes, COUNT(DISTINCT account_id) AS cancelaram
    FROM subscriptions
    WHERE end_date IS NOT NULL
    GROUP BY 1
),
taxa AS (
    SELECT
        a.mes,
        LAG(a.clientes) OVER (ORDER BY a.mes)                                  AS base,
        COALESCE(c.cancelaram, 0)                                              AS cancelaram,
        1.0 * COALESCE(c.cancelaram, 0) / LAG(a.clientes) OVER (ORDER BY a.mes) AS churn
    FROM ativos AS a
    LEFT JOIN cancelados AS c USING (mes)
)
SELECT
    to_char(mes, 'YYYY-MM')                                                     AS mes,
    base                                                                        AS clientes_no_inicio,
    cancelaram,
    ROUND(100 * churn, 2)                                                       AS churn_pct,
    ROUND(100 * AVG(churn) OVER (ORDER BY mes ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS media_movel_3m_pct
FROM taxa
WHERE base IS NOT NULL
ORDER BY mes DESC;
