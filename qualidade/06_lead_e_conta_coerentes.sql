-- Regra: lead convertido vira exatamente uma conta, a conta nasce na data da
-- conversão, e todo cliente faturado ganhou um primeiro negócio.
-- Quebra aqui faz a conversão de marketing (consulta 01) e o CAC (22) divergirem.
-- Devolve cada inconsistência (esperado: nenhuma).
SELECT 'convertido sem conta' AS problema, l.lead_id AS registro
FROM leads AS l
LEFT JOIN accounts AS a ON a.source_lead_id = l.lead_id
WHERE l.status = 'convertido' AND a.account_id IS NULL
UNION ALL
SELECT 'conta de lead não convertido', a.account_id
FROM accounts AS a
JOIN leads AS l ON l.lead_id = a.source_lead_id
WHERE l.status <> 'convertido' OR a.created_date <> l.converted_date
UNION ALL
SELECT 'faturado sem venda ganha', i.account_id
FROM (SELECT DISTINCT account_id FROM invoices) AS i
WHERE NOT EXISTS (
    SELECT 1 FROM opportunities AS o
    WHERE o.account_id = i.account_id AND o.stage = 'Fechada Ganha' AND o.type = 'novo_negocio'
);
