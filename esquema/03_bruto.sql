-- Camada bruta: os leads como chegam do formulário, com sujeira, e o
-- gabarito de cada problema injetado pelo gerador (projeto 01).
-- Tudo TEXT e sem restrição de propósito: a camada bruta aceita qualquer
-- coisa, e quem decide o que é válido é a limpeza (04_leads_limpos.sql).
DROP SCHEMA IF EXISTS bruto CASCADE;
CREATE SCHEMA bruto;

CREATE TABLE bruto.leads (
    lead_id TEXT, created_date TEXT, first_name TEXT, last_name TEXT, email TEXT,
    phone TEXT, company TEXT, industry TEXT, company_size TEXT, seniority TEXT,
    state TEXT, channel TEXT, campaign_id TEXT, owner_rep_id TEXT, page_views TEXT,
    email_opens TEXT, attended_webinar TEXT, requested_demo TEXT, status TEXT,
    converted_date TEXT
);

CREATE TABLE bruto.gabarito (
    "table" TEXT, record_id TEXT, "column" TEXT, issue TEXT, original_value TEXT
);
