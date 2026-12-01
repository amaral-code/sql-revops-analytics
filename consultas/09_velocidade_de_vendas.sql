-- Pergunta: quanto o funil gera de valor por dia, e o que puxa esse número?
-- Por que importa: velocidade de vendas decompõe a receita em quatro
-- alavancas (volume, taxa de ganho, ticket e ciclo) e mostra qual mexer.
-- Definição: velocidade = oportunidades × win rate × ticket médio ÷ ciclo médio (dias).
-- Técnica: métricas por safra de criação com FILTER. Só safras com 6 meses de
-- maturação depois do fim do trimestre, porque as recentes ainda estão abertas.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
safras AS (
    SELECT
        date_trunc('quarter', created_date)::date                                    AS safra,
        COUNT(*)                                                                     AS oportunidades,
        AVG((stage = 'Fechada Ganha')::int) FILTER (WHERE closed_date IS NOT NULL)   AS win_rate,
        AVG(amount) FILTER (WHERE stage = 'Fechada Ganha')                           AS ticket,
        AVG(closed_date - created_date) FILTER (WHERE stage = 'Fechada Ganha')       AS ciclo
    FROM opportunities
    GROUP BY 1
)
SELECT
    to_char(s.safra, 'YYYY') || ' T' || extract(quarter FROM s.safra) AS safra,
    s.oportunidades,
    ROUND(100 * s.win_rate, 1)                                        AS win_rate_pct,
    ROUND(s.ticket)                                                   AS ticket_medio,
    ROUND(s.ciclo, 1)                                                 AS ciclo_dias,
    ROUND(s.oportunidades * s.win_rate * s.ticket / s.ciclo)          AS velocidade_por_dia
FROM safras AS s
CROSS JOIN corte AS c
WHERE s.safra + INTERVAL '9 months' <= c.dia
ORDER BY s.safra;
