-- Pergunta: quanto a empresa já faturou no ano, comparado ao mesmo ponto do ano passado?
-- Por que importa: é a comparação que o financeiro usa no fechamento de cada mês.
-- Técnica: soma acumulada que reinicia a cada ano (SUM OVER com PARTITION BY)
-- e autojunção para buscar o mesmo mês do ano anterior.
WITH mensal AS (
    SELECT date_trunc('month', invoice_date)::date AS mes, SUM(amount) AS receita
    FROM invoices
    GROUP BY 1
),
acumulado AS (
    SELECT
        mes,
        receita,
        SUM(receita) OVER (PARTITION BY date_trunc('year', mes) ORDER BY mes) AS acumulado_ano
    FROM mensal
)
SELECT
    to_char(a.mes, 'YYYY-MM')                                  AS mes,
    a.receita,
    a.acumulado_ano,
    p.acumulado_ano                                            AS acumulado_ano_anterior,
    ROUND(100 * (a.acumulado_ano / p.acumulado_ano - 1), 1)    AS vs_ano_anterior_pct
FROM acumulado AS a
LEFT JOIN acumulado AS p ON p.mes = (a.mes - INTERVAL '1 year')::date
WHERE extract(year FROM a.mes) = (SELECT extract(year FROM MAX(mes)) FROM mensal)
ORDER BY a.mes;
