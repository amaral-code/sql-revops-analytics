-- Regra: depois que a conta cancela, ela não é faturada, não abre ticket e não avalia.
-- Fatura depois do cancelamento é cobrança indevida; ticket ou avaliação
-- depois dele indica data de cancelamento errada.
-- Devolve cada evento posterior ao cancelamento (esperado: nenhum).
WITH cancelamento AS (
    SELECT account_id, MIN(end_date) AS dia
    FROM subscriptions
    WHERE status = 'cancelada'
    GROUP BY account_id
)
SELECT 'fatura' AS evento, i.account_id, i.invoice_date AS data, c.dia AS cancelou_em
FROM invoices AS i JOIN cancelamento AS c USING (account_id)
WHERE i.invoice_date >= c.dia
UNION ALL
SELECT 'ticket', t.account_id, t.opened_at::date, c.dia
FROM tickets AS t JOIN cancelamento AS c USING (account_id)
WHERE t.opened_at::date >= c.dia
UNION ALL
SELECT 'avaliação', r.account_id, r.review_date, c.dia
FROM reviews AS r JOIN cancelamento AS c USING (account_id)
WHERE r.review_date >= c.dia;
