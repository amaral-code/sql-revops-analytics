-- Pergunta: quanto da receita de 12 meses atrás a base de clientes ainda gera hoje?
-- Por que importa: NRR é a métrica que investidor de SaaS olha primeiro.
-- Acima de 100%, a base cresce sozinha mesmo sem vender para ninguém novo.
-- Definições: para cada mês, pega os clientes faturados 12 meses antes.
-- NRR = MRR deles hoje ÷ MRR deles naquela época (expansão soma, churn zera).
-- GRR = o mesmo, mas cada cliente conta no máximo o que pagava: só mede perda.
-- Técnica: autojunção do MRR por cliente com deslocamento de 12 meses, LEAST.
WITH mensal AS (
    SELECT account_id, date_trunc('month', invoice_date)::date AS mes, SUM(amount) AS mrr
    FROM invoices
    GROUP BY 1, 2
),
pares AS (
    SELECT
        (a.mes + INTERVAL '12 months')::date AS mes,
        a.mrr                                AS mrr_inicio,
        COALESCE(b.mrr, 0)                   AS mrr_hoje  -- quem cancelou vira zero
    FROM mensal AS a
    LEFT JOIN mensal AS b
      ON b.account_id = a.account_id
     AND b.mes = (a.mes + INTERVAL '12 months')::date
)
SELECT
    to_char(mes, 'YYYY-MM')                                          AS mes,
    COUNT(*)                                                         AS clientes_12m_antes,
    SUM(mrr_inicio)                                                  AS mrr_12m_antes,
    SUM(mrr_hoje)                                                    AS mrr_hoje,
    ROUND(100 * SUM(mrr_hoje) / SUM(mrr_inicio), 1)                  AS nrr_pct,
    ROUND(100 * SUM(LEAST(mrr_hoje, mrr_inicio)) / SUM(mrr_inicio), 1) AS grr_pct
FROM pares
WHERE mes <= (SELECT MAX(mes) FROM mensal)
GROUP BY mes
ORDER BY mes DESC;
