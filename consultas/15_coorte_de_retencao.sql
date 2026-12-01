-- Pergunta: de cada turma de clientes, quantos continuam pagando depois de 3, 6, 12 e 24 meses?
-- Por que importa: a coorte mostra se clientes novos ficam mais ou menos
-- tempo que os antigos, coisa que o churn médio esconde.
-- Técnica: coorte por trimestre da primeira fatura, age() para meses de vida,
-- COUNT(DISTINCT) com FILTER. Coorte que ainda não chegou ao mês fica vazia,
-- em vez de aparecer como 0%.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
primeira AS (
    SELECT account_id, MIN(invoice_date) AS inicio
    FROM invoices
    GROUP BY account_id
),
vida AS (
    SELECT
        p.account_id,
        date_trunc('quarter', p.inicio)::date AS coorte,
        (extract(year FROM age(i.invoice_date, p.inicio)) * 12
         + extract(month FROM age(i.invoice_date, p.inicio)))::int AS mes_de_vida
    FROM primeira AS p
    JOIN invoices AS i USING (account_id)
),
retencao AS (
    SELECT
        coorte,
        COUNT(DISTINCT account_id)                                        AS clientes,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 3)         AS m3,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 6)         AS m6,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 12)        AS m12,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 24)        AS m24
    FROM vida
    GROUP BY coorte
)
SELECT
    to_char(r.coorte, 'YYYY') || ' T' || extract(quarter FROM r.coorte) AS coorte,
    r.clientes,
    CASE WHEN r.coorte + INTERVAL '6 months'  <= c.dia THEN ROUND(100.0 * r.m3  / r.clientes, 1) END AS mes_3_pct,
    CASE WHEN r.coorte + INTERVAL '9 months'  <= c.dia THEN ROUND(100.0 * r.m6  / r.clientes, 1) END AS mes_6_pct,
    CASE WHEN r.coorte + INTERVAL '15 months' <= c.dia THEN ROUND(100.0 * r.m12 / r.clientes, 1) END AS mes_12_pct,
    CASE WHEN r.coorte + INTERVAL '27 months' <= c.dia THEN ROUND(100.0 * r.m24 / r.clientes, 1) END AS mes_24_pct
FROM retencao AS r
CROSS JOIN corte AS c
ORDER BY r.coorte;
