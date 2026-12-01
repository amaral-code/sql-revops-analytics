-- Regra: o valor anual da oportunidade é a soma dos itens vezes 12.
-- Se divergir, receita e desconto por produto (consulta 07) contam histórias diferentes.
-- Devolve as oportunidades que não batem (esperado: nenhuma).
SELECT
    o.opportunity_id,
    o.amount                          AS valor_anual,
    SUM(li.monthly_price) * 12        AS soma_dos_itens
FROM opportunities AS o
JOIN opportunity_line_items AS li USING (opportunity_id)
GROUP BY o.opportunity_id, o.amount
HAVING ABS(o.amount - SUM(li.monthly_price) * 12) > 0.01 * COUNT(*);
