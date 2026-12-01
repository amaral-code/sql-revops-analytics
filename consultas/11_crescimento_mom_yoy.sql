-- Pergunta: quanto o MRR cresce de um mês para o outro e de um ano para o outro?
-- Por que importa: o mês a mês reage rápido; o ano a ano elimina a
-- sazonalidade. Os dois juntos dizem se a empresa está acelerando.
-- Técnica: LAG com deslocamento 1 e 12 sobre uma janela nomeada (WINDOW).
WITH mensal AS (
    SELECT date_trunc('month', invoice_date)::date AS mes, SUM(amount) AS mrr
    FROM invoices
    GROUP BY 1
)
SELECT
    to_char(mes, 'YYYY-MM')                              AS mes,
    mrr,
    ROUND(100 * (mrr / LAG(mrr) OVER w - 1), 1)          AS mom_pct,
    ROUND(100 * (mrr / LAG(mrr, 12) OVER w - 1), 1)      AS yoy_pct
FROM mensal
WINDOW w AS (ORDER BY mes)
ORDER BY mes DESC;
