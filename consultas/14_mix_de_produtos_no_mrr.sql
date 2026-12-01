-- Pergunta: quais produtos sustentam o MRR atual?
-- Por que importa: mostra a dependência de poucos produtos (curva de Pareto)
-- e onde vale investir em cross-sell.
-- Técnica: agregação dentro de função de janela (SUM(SUM(...)) OVER),
-- participação e participação acumulada.
SELECT
    p.name                                                            AS produto,
    p.category                                                        AS categoria,
    COUNT(*)                                                          AS assinaturas_ativas,
    SUM(s.mrr)                                                        AS mrr,
    ROUND(100 * SUM(s.mrr) / SUM(SUM(s.mrr)) OVER (), 1)              AS participacao_pct,
    ROUND(100 * SUM(SUM(s.mrr)) OVER (ORDER BY SUM(s.mrr) DESC)
              / SUM(SUM(s.mrr)) OVER (), 1)                           AS acumulado_pct
FROM subscriptions AS s
JOIN products AS p USING (product_id)
WHERE s.status = 'ativa'
GROUP BY p.product_id, p.name, p.category
ORDER BY mrr DESC;
