-- Pergunta: como o MRR evoluiu, sem o ruído de mês a mês?
-- Por que importa: MRR é o número principal de uma SaaS; a média móvel
-- separa tendência de oscilação pontual.
-- Técnica: date_trunc, média móvel de 3 meses com AVG OVER (ROWS).
-- Definição: MRR é a soma das faturas do mês (uma por cliente ativo).
WITH mensal AS (
    SELECT
        date_trunc('month', invoice_date)::date AS mes,
        SUM(amount)                             AS mrr,
        COUNT(*)                                AS clientes
    FROM invoices
    GROUP BY 1
)
SELECT
    to_char(mes, 'YYYY-MM')                                                    AS mes,
    mrr,
    clientes,
    ROUND(AVG(mrr) OVER (ORDER BY mes ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)) AS media_movel_3m,
    ROUND(mrr / clientes, 2)                                                   AS arpa
FROM mensal
ORDER BY mes DESC;
