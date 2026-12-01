-- Pergunta: quais clientes ativos o time de sucesso do cliente deve ligar esta semana?
-- Por que importa: churn evitado vale mais que venda nova, e a lista precisa
-- estar pronta na segunda-feira.
-- Técnica: LEFT JOIN LATERAL para buscar os sinais recentes de cada cliente,
-- pontuação com CASE.
-- Regra: pesos escolhidos à mão a partir da consulta 25 e do glossário de
-- sinais do projeto 01. O projeto 15 troca esta regra por um modelo.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
ativos AS (
    SELECT account_id, SUM(mrr) AS mrr
    FROM subscriptions
    WHERE status = 'ativa'
    GROUP BY account_id
),
sinais AS (
    SELECT a.account_id, a.mrr, t.tickets_90d, i.atrasos_6m, r.ultima_nota, t.csat_medio
    FROM ativos AS a
    CROSS JOIN corte AS c
    LEFT JOIN LATERAL (
        SELECT
            COUNT(*) FILTER (WHERE opened_at >= c.dia - INTERVAL '90 days') AS tickets_90d,
            AVG(csat)                                                       AS csat_medio
        FROM tickets
        WHERE account_id = a.account_id
    ) AS t ON TRUE
    LEFT JOIN LATERAL (
        SELECT COUNT(*) AS atrasos_6m
        FROM invoices
        WHERE account_id = a.account_id
          AND status = 'paga_com_atraso'
          AND invoice_date >= c.dia - INTERVAL '6 months'
    ) AS i ON TRUE
    LEFT JOIN LATERAL (
        SELECT rating AS ultima_nota
        FROM reviews
        WHERE account_id = a.account_id
        ORDER BY review_date DESC
        LIMIT 1
    ) AS r ON TRUE
)
SELECT
    acc.name                                                    AS cliente,
    acc.company_size                                            AS porte,
    s.mrr,
    s.tickets_90d,
    s.atrasos_6m,
    s.ultima_nota,
    ROUND(s.csat_medio, 1)                                      AS csat_medio,
    2 * s.tickets_90d
      + 3 * s.atrasos_6m
      + CASE WHEN s.ultima_nota <= 2 THEN 3 ELSE 0 END
      + CASE WHEN s.csat_medio < 3 THEN 2 ELSE 0 END            AS pontos_de_risco
FROM sinais AS s
JOIN accounts AS acc USING (account_id)
ORDER BY pontos_de_risco DESC, s.mrr DESC
LIMIT 15;
