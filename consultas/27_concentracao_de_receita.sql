-- Pergunta: quanto do MRR depende dos maiores clientes?
-- Por que importa: se 10% dos clientes fazem metade da receita, perder um
-- deles é um trimestre ruim. Define quem recebe atendimento dedicado.
-- Técnica: NTILE(10) para decis, participação e participação acumulada
-- com SUM(SUM()) OVER.
WITH atual AS (
    SELECT account_id, SUM(mrr) AS mrr
    FROM subscriptions
    WHERE status = 'ativa'
    GROUP BY account_id
),
decis AS (
    SELECT account_id, mrr, NTILE(10) OVER (ORDER BY mrr DESC, account_id) AS decil
    FROM atual
)
SELECT
    decil,
    COUNT(*)                                                              AS clientes,
    MIN(mrr)                                                              AS menor_mrr,
    MAX(mrr)                                                              AS maior_mrr,
    SUM(mrr)                                                              AS mrr,
    ROUND(100 * SUM(mrr) / SUM(SUM(mrr)) OVER (), 1)                      AS participacao_pct,
    ROUND(100 * SUM(SUM(mrr)) OVER (ORDER BY decil) / SUM(SUM(mrr)) OVER (), 1) AS acumulado_pct
FROM decis
GROUP BY decil
ORDER BY decil;
