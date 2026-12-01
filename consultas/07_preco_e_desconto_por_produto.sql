-- Pergunta: quanto desconto damos em cada produto, e quanto cada um traz de receita?
-- Por que importa: desconto alto em produto que vende sozinho é margem jogada fora.
-- Técnica: JOIN de três tabelas, média de booleano como percentual.
SELECT
    p.name                                          AS produto,
    p.category                                      AS categoria,
    COUNT(*)                                        AS itens_vendidos,
    p.monthly_price                                 AS preco_tabela,
    ROUND(AVG(li.monthly_price), 2)                 AS preco_medio_praticado,
    ROUND(100 * AVG(li.discount), 1)                AS desconto_medio_pct,
    ROUND(100.0 * AVG((li.discount > 0)::int), 1)   AS com_desconto_pct,
    ROUND(SUM(li.monthly_price) * 12)               AS valor_anual_contratado
FROM opportunity_line_items AS li
JOIN opportunities AS o USING (opportunity_id)
JOIN products AS p ON p.product_id = li.product_id
WHERE o.stage = 'Fechada Ganha'
GROUP BY p.product_id, p.name, p.category, p.monthly_price
ORDER BY valor_anual_contratado DESC;
