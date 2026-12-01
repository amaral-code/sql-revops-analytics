-- Regra: cada conta tem exatamente um contato principal.
-- Sem ele o CRM não sabe para quem mandar a fatura; com dois, manda duplicado.
-- Devolve as contas fora da regra (esperado: nenhuma).
SELECT
    a.account_id,
    COUNT(c.contact_id) FILTER (WHERE c.is_primary) AS principais
FROM accounts AS a
LEFT JOIN contacts AS c USING (account_id)
GROUP BY a.account_id
HAVING COUNT(c.contact_id) FILTER (WHERE c.is_primary) <> 1;
