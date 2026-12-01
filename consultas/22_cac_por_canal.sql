-- Pergunta: quanto custa conquistar um cliente em cada canal de marketing?
-- Por que importa: o CAC decide onde investir o próximo real de marketing.
-- Técnica: CTEs de custo, leads e clientes juntadas por canal, RANK.
-- Definições: cliente = lead que virou conta e pagou pelo menos uma fatura.
-- CAC aqui só conta mídia e eventos (custo das campanhas), não salário do
-- time de vendas, que este banco não tem.
WITH custo AS (
    SELECT channel, SUM(cost) AS investimento
    FROM campaigns
    GROUP BY channel
),
leads_por_canal AS (
    SELECT channel, COUNT(*) AS leads
    FROM leads
    GROUP BY channel
),
clientes AS (
    SELECT l.channel, COUNT(*) AS clientes
    FROM accounts AS a
    JOIN leads AS l ON l.lead_id = a.source_lead_id
    WHERE EXISTS (SELECT 1 FROM invoices AS i WHERE i.account_id = a.account_id)
    GROUP BY l.channel
)
SELECT
    RANK() OVER (ORDER BY c.investimento / cl.clientes)   AS posicao,
    c.channel                                             AS canal,
    ROUND(c.investimento)                                 AS investimento,
    lc.leads,
    cl.clientes,
    ROUND(c.investimento / lc.leads, 2)                   AS custo_por_lead,
    ROUND(100.0 * cl.clientes / lc.leads, 1)              AS lead_para_cliente_pct,
    ROUND(c.investimento / cl.clientes)                   AS cac
FROM custo AS c
JOIN leads_por_canal AS lc USING (channel)
JOIN clientes AS cl USING (channel)
ORDER BY posicao;
