-- Pergunta: quem tem o produto A costuma ter também o produto B?
-- Por que importa: dá ao vendedor o próximo produto a oferecer para cada conta.
-- Técnica: autojunção da cesta de produtos, suporte, confiança e lift
-- (análise de cesta de compras em SQL puro).
-- Definições: confiança = P(B | A). Lift = confiança ÷ P(B); acima de 1,
-- ter A aumenta a chance de ter B.
WITH cestas AS (
    SELECT DISTINCT o.account_id, p.name AS produto
    FROM opportunity_line_items AS li
    JOIN opportunities AS o USING (opportunity_id)
    JOIN products AS p ON p.product_id = li.product_id
    WHERE o.stage = 'Fechada Ganha'
),
total AS (
    SELECT COUNT(DISTINCT account_id) AS clientes FROM cestas
),
frequencia AS (
    SELECT produto, COUNT(*) AS clientes FROM cestas GROUP BY produto
),
pares AS (
    SELECT a.produto AS tem, b.produto AS tambem_tem, COUNT(*) AS clientes
    FROM cestas AS a
    JOIN cestas AS b ON b.account_id = a.account_id AND b.produto <> a.produto
    GROUP BY a.produto, b.produto
)
SELECT
    pr.tem,
    pr.tambem_tem,
    pr.clientes                                                        AS clientes_com_os_dois,
    ROUND(100.0 * pr.clientes / fa.clientes, 1)                        AS confianca_pct,
    ROUND(100.0 * fb.clientes / t.clientes, 1)                         AS base_pct,
    ROUND((1.0 * pr.clientes / fa.clientes) / (1.0 * fb.clientes / t.clientes), 2) AS lift
FROM pares AS pr
JOIN frequencia AS fa ON fa.produto = pr.tem
JOIN frequencia AS fb ON fb.produto = pr.tambem_tem
CROSS JOIN total AS t
WHERE pr.clientes >= 20  -- par raro dá lift alto por acaso
ORDER BY lift DESC, clientes_com_os_dois DESC
LIMIT 10;
