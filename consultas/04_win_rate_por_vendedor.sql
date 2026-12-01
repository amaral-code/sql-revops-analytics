-- Pergunta: quais vendedores convertem mais oportunidades, comparados ao time?
-- Por que importa: separa quem precisa de treino de quem pode ensinar.
-- Técnica: FILTER, RANK, média do time com SUM OVER () e diferença em pontos percentuais.
WITH fechadas AS (
    SELECT
        rep_id,
        COUNT(*)                                                AS fechadas,
        COUNT(*) FILTER (WHERE stage = 'Fechada Ganha')         AS ganhas,
        SUM(amount) FILTER (WHERE stage = 'Fechada Ganha')      AS valor_anual_ganho
    FROM opportunities
    WHERE closed_date IS NOT NULL
    GROUP BY rep_id
)
SELECT
    RANK() OVER (ORDER BY 1.0 * f.ganhas / f.fechadas DESC)            AS posicao,
    r.name                                                             AS vendedor,
    r.region                                                           AS regiao,
    f.fechadas,
    f.ganhas,
    ROUND(100.0 * f.ganhas / f.fechadas, 1)                            AS win_rate_pct,
    ROUND(100.0 * f.ganhas / f.fechadas
          - 100.0 * SUM(f.ganhas) OVER () / SUM(f.fechadas) OVER (), 1) AS vs_time_pp,
    f.valor_anual_ganho
FROM fechadas AS f
JOIN sales_reps AS r USING (rep_id)
WHERE f.fechadas >= 30  -- abaixo disso a taxa oscila demais para comparar
ORDER BY posicao, vendedor;
