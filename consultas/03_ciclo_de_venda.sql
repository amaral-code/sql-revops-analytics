-- Pergunta: quanto tempo leva para fechar uma venda, e isso mudou com os anos?
-- Por que importa: o ciclo define quando a receita do pipeline vira caixa.
-- Técnica: PERCENTILE_CONT (mediana e p90), GROUPING SETS para subtotais.
SELECT
    type                                                                     AS tipo,
    COALESCE(extract(year FROM closed_date)::text, 'todos')                  AS ano,
    COUNT(*)                                                                 AS vendas_ganhas,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY closed_date - created_date)  AS mediana_dias,
    PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY closed_date - created_date)  AS p90_dias
FROM opportunities
WHERE stage = 'Fechada Ganha'
GROUP BY GROUPING SETS ((type, extract(year FROM closed_date)), (type))
ORDER BY tipo, ano;
