-- Pergunta: quantos clientes compram de novo, e quanto tempo depois da primeira venda?
-- Por que importa: expansão custa menos que venda nova; é a alavanca mais
-- barata de crescimento.
-- Técnica: LEFT JOIN entre primeira venda e primeira expansão,
-- GROUPING SETS para ver por safra e o total.
-- Cuidado: clientes antigos tiveram mais tempo para expandir; por isso a
-- quebra por ano da primeira venda.
WITH clientes AS (
    SELECT account_id, MIN(closed_date) AS primeira_venda
    FROM opportunities
    WHERE stage = 'Fechada Ganha' AND type = 'novo_negocio'
    GROUP BY account_id
),
expansoes AS (
    SELECT account_id, MIN(closed_date) AS primeira_expansao, SUM(amount) AS valor
    FROM opportunities
    WHERE stage = 'Fechada Ganha' AND type = 'expansao'
    GROUP BY account_id
)
SELECT
    COALESCE(extract(year FROM c.primeira_venda)::text, 'todos')                   AS ano_da_primeira_venda,
    COUNT(*)                                                                       AS clientes,
    COUNT(e.account_id)                                                            AS expandiram,
    ROUND(100.0 * COUNT(e.account_id) / COUNT(*), 1)                               AS expandiram_pct,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY e.primeira_expansao - c.primeira_venda) AS mediana_dias_ate_expandir,
    ROUND(SUM(e.valor))                                                            AS valor_anual_de_expansao
FROM clientes AS c
LEFT JOIN expansoes AS e USING (account_id)
GROUP BY GROUPING SETS ((extract(year FROM c.primeira_venda)), ())
ORDER BY ano_da_primeira_venda;
