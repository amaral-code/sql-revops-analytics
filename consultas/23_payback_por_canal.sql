-- Pergunta: em quantos meses cada canal devolve o custo de conquistar o cliente?
-- Por que importa: CAC baixo não basta; o canal precisa trazer cliente que
-- paga o suficiente e fica tempo suficiente.
-- Técnica: receita do primeiro ano por cliente com janela de datas,
-- CTE reaproveitando o CAC, razão receita ÷ CAC.
-- Definições: só entram clientes com 12 meses possíveis de faturamento até o
-- corte, para o primeiro ano estar completo. Payback = CAC ÷ receita média
-- mensal do primeiro ano (quem cancelou cedo puxa a média para baixo, como deve).
-- Limite: com os custos do gerador o payback sai irreal de tão curto (meses,
-- não anos), porque o CAC só tem mídia e eventos, sem o time de vendas. A
-- comparação ENTRE canais continua válida; o valor absoluto, não.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
primeira AS (
    SELECT account_id, MIN(invoice_date) AS inicio
    FROM invoices
    GROUP BY account_id
),
primeiro_ano AS (
    SELECT p.account_id, SUM(i.amount) AS receita_12m
    FROM primeira AS p
    CROSS JOIN corte AS c
    JOIN invoices AS i
      ON i.account_id = p.account_id
     AND i.invoice_date < p.inicio + INTERVAL '12 months'
    WHERE p.inicio + INTERVAL '12 months' <= c.dia
    GROUP BY p.account_id
),
por_canal AS (
    SELECT l.channel, COUNT(*) AS clientes, AVG(pa.receita_12m) AS receita_12m
    FROM primeiro_ano AS pa
    JOIN accounts AS a USING (account_id)
    JOIN leads AS l ON l.lead_id = a.source_lead_id
    GROUP BY l.channel
),
-- mesmo CAC da consulta 22: investimento do canal ÷ clientes do canal
custo AS (
    SELECT channel, SUM(cost) AS investimento
    FROM campaigns
    GROUP BY channel
),
clientes AS (
    SELECT l.channel, COUNT(*) AS clientes
    FROM accounts AS a
    JOIN leads AS l ON l.lead_id = a.source_lead_id
    WHERE EXISTS (SELECT 1 FROM invoices AS i WHERE i.account_id = a.account_id)
    GROUP BY l.channel
),
cac AS (
    SELECT channel, investimento / clientes AS cac
    FROM custo
    JOIN clientes USING (channel)
)
SELECT
    pc.channel                                   AS canal,
    pc.clientes                                  AS clientes_com_12_meses,
    ROUND(c.cac)                                 AS cac,
    ROUND(pc.receita_12m)                        AS receita_primeiro_ano,
    ROUND(pc.receita_12m / c.cac, 1)             AS receita_sobre_cac,
    ROUND(c.cac / (pc.receita_12m / 12), 1)      AS payback_meses
FROM por_canal AS pc
JOIN cac AS c USING (channel)
ORDER BY payback_meses;
