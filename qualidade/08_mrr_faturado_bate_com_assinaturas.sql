-- Regra: a fatura de cada cliente é a soma das assinaturas que ele tinha
-- naquela data. É a reconciliação entre faturamento e contrato.
-- Divergência aqui é cobrança errada ou assinatura esquecida.
-- Devolve as faturas que não batem (esperado: nenhuma).
SELECT
    i.invoice_id,
    i.account_id,
    i.invoice_date,
    i.amount                                   AS faturado,
    COALESCE(SUM(s.mrr), 0)                    AS contratado
FROM invoices AS i
LEFT JOIN subscriptions AS s
  ON s.account_id = i.account_id
 AND s.start_date <= i.invoice_date
 AND (s.end_date IS NULL OR s.end_date > i.invoice_date)
GROUP BY i.invoice_id, i.account_id, i.invoice_date, i.amount
HAVING ABS(i.amount - COALESCE(SUM(s.mrr), 0)) > 0.01;
