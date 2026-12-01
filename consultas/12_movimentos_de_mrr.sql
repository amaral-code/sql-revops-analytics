-- Pergunta: de onde vem o crescimento do MRR em cada mês: clientes novos, expansão ou perda?
-- Por que importa: dois meses com o mesmo crescimento podem ser saudáveis
-- (muita venda nova) ou frágeis (venda alta tapando churn alto).
-- Técnica: UNION ALL de entradas e saídas, FILTER, soma acumulada.
-- Definições: novo = assinaturas da primeira venda; expansão = de vendas a
-- quem já é cliente; perdido = MRR das assinaturas canceladas no mês.
WITH movimentos AS (
    SELECT
        date_trunc('month', s.start_date)::date                     AS mes,
        COALESCE(SUM(s.mrr) FILTER (WHERE o.type = 'novo_negocio'), 0) AS novo,
        COALESCE(SUM(s.mrr) FILTER (WHERE o.type = 'expansao'), 0)     AS expansao,
        0                                                              AS perdido
    FROM subscriptions AS s
    JOIN opportunities AS o USING (opportunity_id)
    GROUP BY 1
    UNION ALL
    SELECT date_trunc('month', end_date)::date, 0, 0, SUM(mrr)
    FROM subscriptions
    WHERE end_date IS NOT NULL
    GROUP BY 1
),
por_mes AS (
    SELECT mes, SUM(novo) AS novo, SUM(expansao) AS expansao, SUM(perdido) AS perdido
    FROM movimentos
    GROUP BY mes
)
SELECT
    to_char(mes, 'YYYY-MM')                                      AS mes,
    novo,
    expansao,
    -perdido                                                     AS perdido,
    novo + expansao - perdido                                    AS mrr_novo_liquido,
    SUM(novo + expansao - perdido) OVER (ORDER BY mes)           AS mrr_acumulado,
    ROUND(100 * perdido / NULLIF(novo + expansao, 0), 1)         AS perdido_sobre_ganho_pct
FROM por_mes
ORDER BY mes DESC;
