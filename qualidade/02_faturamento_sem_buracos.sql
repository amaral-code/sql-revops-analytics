-- Regra: cliente ativo é faturado todo mês, do primeiro ao último, sem pular.
-- Um mês pulado derruba o MRR daquele mês e infla o churn sem ninguém cancelar.
-- Devolve cada salto maior que um mês (esperado: nenhum).
WITH sequencia AS (
    SELECT
        account_id,
        invoice_date,
        LEAD(invoice_date) OVER (PARTITION BY account_id ORDER BY invoice_date) AS proxima
    FROM invoices
)
SELECT account_id, invoice_date, proxima
FROM sequencia
WHERE proxima IS NOT NULL
  AND age(proxima, invoice_date) <> INTERVAL '1 month'
  -- 31 de janeiro + 1 mês = 28 de fevereiro, e o mês seguinte volta a ser dia 28
  AND date_trunc('month', proxima) <> date_trunc('month', invoice_date) + INTERVAL '1 month';
