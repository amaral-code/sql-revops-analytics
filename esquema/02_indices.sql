-- Índices nas chaves estrangeiras mais usadas em junção.
-- O PostgreSQL indexa sozinho a chave primária, mas não a estrangeira: sem
-- estes índices, cada busca "tickets deste cliente" lê a tabela inteira.
SET search_path TO novatech;

CREATE INDEX ix_tickets_conta       ON tickets (account_id, opened_at);
CREATE INDEX ix_faturas_conta       ON invoices (account_id, invoice_date);
CREATE INDEX ix_avaliacoes_conta    ON reviews (account_id, review_date DESC);
CREATE INDEX ix_assinaturas_conta   ON subscriptions (account_id);
CREATE INDEX ix_oportunidades_conta ON opportunities (account_id);
CREATE INDEX ix_itens_oportunidade  ON opportunity_line_items (opportunity_id);
CREATE INDEX ix_leads_canal         ON leads (channel);
