-- Pergunta: quanto vale, em receita, um cliente de cada plano ao longo da vida?
-- Por que importa: o LTV diz quanto dá para gastar para conquistar cada tipo
-- de cliente.
-- Técnica: DISTINCT ON para o plano da primeira venda, CTEs independentes
-- juntadas no fim.
-- Definição: LTV de receita = ARPA mensal ÷ churn mensal. Não desconta
-- custo de servir, que este banco não tem; é um teto, não o lucro.
WITH plano AS (
    SELECT DISTINCT ON (s.account_id) s.account_id, p.name AS plano
    FROM subscriptions AS s
    JOIN products AS p USING (product_id)
    WHERE p.category = 'plataforma'
    ORDER BY s.account_id, s.start_date
),
faturamento AS (
    SELECT pl.plano, COUNT(DISTINCT i.account_id) AS clientes, COUNT(*) AS clientes_mes, AVG(i.amount) AS arpa
    FROM invoices AS i
    JOIN plano AS pl USING (account_id)
    GROUP BY pl.plano
),
cancelados AS (
    SELECT pl.plano, COUNT(DISTINCT s.account_id) AS cancelaram
    FROM subscriptions AS s
    JOIN plano AS pl USING (account_id)
    WHERE s.status = 'cancelada'
    GROUP BY pl.plano
)
SELECT
    f.plano,
    f.clientes,
    ROUND(f.arpa, 2)                                       AS arpa_mensal,
    c.cancelaram,
    ROUND(100.0 * c.cancelaram / f.clientes_mes, 2)        AS churn_mensal_pct,
    ROUND(1.0 * f.clientes_mes / c.cancelaram, 1)          AS vida_media_meses,
    ROUND(f.arpa * f.clientes_mes / c.cancelaram)          AS ltv
FROM faturamento AS f
JOIN cancelados AS c USING (plano)
ORDER BY ltv DESC;
