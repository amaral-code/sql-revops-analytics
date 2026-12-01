-- Camada semântica: uma linha por coisa que o negócio conta (cliente,
-- oportunidade, mês), com as junções já feitas e os nomes em português.
-- É o que o dashboard do projeto 10 lê: a regra de "o que é cliente ativo"
-- fica aqui, num lugar só, e não espalhada em cada gráfico.
SET search_path TO novatech;

-- Uma linha por cliente que pagou pelo menos uma fatura.
CREATE OR REPLACE VIEW vw_clientes AS
WITH faturas AS (
    SELECT account_id, MIN(invoice_date) AS inicio, COUNT(*) AS meses_faturados, SUM(amount) AS receita_total
    FROM invoices
    GROUP BY account_id
),
plano AS (
    SELECT DISTINCT ON (s.account_id) s.account_id, p.name AS plano
    FROM subscriptions AS s
    JOIN products AS p USING (product_id)
    WHERE p.category = 'plataforma'
    ORDER BY s.account_id, s.start_date
),
assinaturas AS (
    SELECT
        account_id,
        MAX(end_date)                                  AS cancelou_em,
        COALESCE(SUM(mrr) FILTER (WHERE status = 'ativa'), 0) AS mrr_atual
    FROM subscriptions
    GROUP BY account_id
)
SELECT
    a.account_id,
    a.name              AS cliente,
    a.industry          AS setor,
    a.company_size      AS porte,
    a.state             AS uf,
    l.channel           AS canal,
    r.name              AS vendedor,
    r.region            AS regiao,
    pl.plano,
    f.inicio,
    s.cancelou_em,
    s.cancelou_em IS NULL AS ativo,
    f.meses_faturados,
    s.mrr_atual,
    f.receita_total
FROM faturas AS f
JOIN accounts AS a USING (account_id)
JOIN leads AS l ON l.lead_id = a.source_lead_id
JOIN sales_reps AS r ON r.rep_id = a.owner_rep_id
JOIN plano AS pl USING (account_id)
JOIN assinaturas AS s USING (account_id);

-- Uma linha por oportunidade, com uma coluna por etapa alcançada:
-- é o formato que um gráfico de funil precisa.
CREATE OR REPLACE VIEW vw_oportunidades AS
WITH etapas AS (
    SELECT
        opportunity_id,
        bool_or(stage = 'Qualificação')  AS chegou_qualificacao,
        bool_or(stage = 'Descoberta')    AS chegou_descoberta,
        bool_or(stage = 'Proposta')      AS chegou_proposta,
        bool_or(stage = 'Negociação')    AS chegou_negociacao,
        bool_or(stage = 'Fechada Ganha') AS ganhou
    FROM opportunity_stage_history
    GROUP BY opportunity_id
)
SELECT
    o.opportunity_id,
    o.type                         AS tipo,
    o.stage                        AS etapa_atual,
    o.created_date                 AS criada_em,
    o.closed_date                  AS fechada_em,
    o.amount                       AS valor_anual,
    o.loss_reason                  AS motivo_da_perda,
    o.closed_date - o.created_date AS ciclo_dias,
    r.name                         AS vendedor,
    r.region                       AS regiao,
    a.company_size                 AS porte,
    a.industry                     AS setor,
    l.channel                      AS canal,
    e.chegou_qualificacao,
    e.chegou_descoberta,
    e.chegou_proposta,
    e.chegou_negociacao,
    e.ganhou
FROM opportunities AS o
JOIN etapas AS e USING (opportunity_id)
JOIN sales_reps AS r ON r.rep_id = o.rep_id
JOIN accounts AS a ON a.account_id = o.account_id
JOIN leads AS l ON l.lead_id = a.source_lead_id;

-- Uma linha por mês, com as métricas de receita da consulta 10.
CREATE OR REPLACE VIEW vw_mrr_mensal AS
SELECT
    date_trunc('month', invoice_date)::date  AS mes,
    SUM(amount)                              AS mrr,
    COUNT(*)                                 AS clientes,
    ROUND(SUM(amount) / COUNT(*), 2)         AS arpa
FROM invoices
GROUP BY 1;
