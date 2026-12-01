-- Regra: o cancelamento é da conta, então todas as assinaturas dela terminam juntas.
-- Conta com uma assinatura ativa e outra cancelada seria contada como
-- cliente ativo e como churn ao mesmo tempo.
-- Devolve as contas com situações misturadas (esperado: nenhuma).
SELECT
    account_id,
    COUNT(*) FILTER (WHERE status = 'ativa')      AS ativas,
    COUNT(*) FILTER (WHERE status = 'cancelada')  AS canceladas,
    COUNT(DISTINCT end_date)                      AS datas_de_fim
FROM subscriptions
GROUP BY account_id
HAVING COUNT(DISTINCT status) > 1 OR COUNT(DISTINCT end_date) > 1;
