-- Pergunta: o suporte resolve mais rápido os tickets mais urgentes?
-- Por que importa: SLA por prioridade é contrato com o cliente; urgente
-- resolvido devagar vira cancelamento.
-- Técnica: diferença de TIMESTAMP em horas com extract(epoch), PERCENTILE_CONT,
-- média de booleano, ordem de categoria com array_position.
SELECT
    priority                                                              AS prioridade,
    COUNT(*)                                                              AS tickets,
    COUNT(*) FILTER (WHERE status = 'aberto')                             AS abertos,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (
        ORDER BY extract(epoch FROM closed_at - opened_at) / 3600)::numeric, 1) AS mediana_horas,
    ROUND(PERCENTILE_CONT(0.9) WITHIN GROUP (
        ORDER BY extract(epoch FROM closed_at - opened_at) / 3600)::numeric, 1) AS p90_horas,
    -- só os resolvidos entram: closed_at nulo vira NULL e AVG ignora
    ROUND(100.0 * AVG((closed_at - opened_at <= INTERVAL '24 hours')::int), 1) AS resolvidos_em_24h_pct
FROM tickets
GROUP BY priority
ORDER BY array_position(ARRAY['urgente', 'alta', 'média', 'baixa'], priority);
