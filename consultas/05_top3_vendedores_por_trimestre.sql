-- Pergunta: quem foram os 3 maiores vendedores de cada um dos últimos 4 trimestres?
-- Por que importa: ranking recorrente para comissão e reconhecimento.
-- Técnica: ROW_NUMBER com PARTITION BY (top N por grupo), DENSE_RANK para
-- recência e participação no trimestre com SUM OVER (PARTITION BY).
WITH receita AS (
    SELECT
        date_trunc('quarter', closed_date)::date AS trimestre,
        rep_id,
        COUNT(*)                                 AS vendas,
        SUM(amount)                              AS valor_anual
    FROM opportunities
    WHERE stage = 'Fechada Ganha'
    GROUP BY 1, 2
),
ranqueado AS (
    SELECT
        receita.*,
        ROW_NUMBER() OVER (PARTITION BY trimestre ORDER BY valor_anual DESC, rep_id)  AS posicao,
        ROUND(100.0 * valor_anual / SUM(valor_anual) OVER (PARTITION BY trimestre), 1) AS participacao_pct,
        DENSE_RANK() OVER (ORDER BY trimestre DESC)                                    AS recencia
    FROM receita
)
SELECT
    to_char(k.trimestre, 'YYYY') || ' T' || extract(quarter FROM k.trimestre) AS trimestre,
    k.posicao,
    r.name AS vendedor,
    k.vendas,
    k.valor_anual,
    k.participacao_pct
FROM ranqueado AS k
JOIN sales_reps AS r USING (rep_id)
WHERE k.posicao <= 3 AND k.recencia <= 4
ORDER BY k.trimestre DESC, k.posicao;
