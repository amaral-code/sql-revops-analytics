-- Pergunta: a conversão de lead em cliente está melhorando ao longo do tempo?
-- Por que importa: a taxa geral esconde a tendência. Por safra (trimestre de
-- entrada do lead) dá para ver se marketing e vendas estão evoluindo.
-- Técnica: coorte por safra, FILTER, média móvel com AVG OVER (ROWS).
-- Cuidado: lead recente ainda pode converter. Só entram safras com 90 dias
-- de maturação depois do fim do trimestre, senão as últimas parecem piores.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia  -- fim do período gerado pelo novatech
),
safras AS (
    SELECT
        date_trunc('quarter', created_date)::date        AS safra,
        COUNT(*)                                         AS leads,
        COUNT(*) FILTER (WHERE status = 'convertido')    AS convertidos
    FROM leads
    GROUP BY 1
)
SELECT
    to_char(s.safra, 'YYYY') || ' T' || extract(quarter FROM s.safra) AS safra,
    s.leads,
    s.convertidos,
    ROUND(100.0 * s.convertidos / s.leads, 1)                         AS conversao_pct,
    ROUND(AVG(100.0 * s.convertidos / s.leads)
          OVER (ORDER BY s.safra ROWS BETWEEN 3 PRECEDING AND CURRENT ROW), 1) AS media_movel_4t_pct
FROM safras AS s
CROSS JOIN corte AS c
WHERE s.safra + INTERVAL '3 months 90 days' <= c.dia
ORDER BY s.safra;
