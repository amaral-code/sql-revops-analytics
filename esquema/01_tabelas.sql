-- Esquema da NovaTech no PostgreSQL.
-- Mesmas 13 tabelas do gerador (novatech v1.1.0), com tipos de verdade,
-- chaves e regras de negócio em CHECK: o banco recusa dado impossível
-- em vez de deixar a consulta descobrir depois.

DROP SCHEMA IF EXISTS novatech CASCADE;
CREATE SCHEMA novatech;
SET search_path TO novatech;

CREATE TABLE products (
    product_id     TEXT PRIMARY KEY,
    name           TEXT NOT NULL UNIQUE,
    category       TEXT NOT NULL CHECK (category IN ('plataforma', 'add-on', 'serviço')),
    monthly_price  NUMERIC(10, 2) NOT NULL CHECK (monthly_price > 0)
);

CREATE TABLE sales_reps (
    rep_id  TEXT PRIMARY KEY,
    name    TEXT NOT NULL,
    email   TEXT NOT NULL UNIQUE,
    region  TEXT NOT NULL,
    -- variável da simulação; nenhuma consulta deve usá-la
    skill   NUMERIC(6, 3)
);

CREATE TABLE campaigns (
    campaign_id  TEXT PRIMARY KEY,
    name         TEXT NOT NULL,
    channel      TEXT NOT NULL,
    start_date   DATE NOT NULL,
    end_date     DATE NOT NULL CHECK (end_date >= start_date),
    cost         NUMERIC(12, 2) NOT NULL CHECK (cost >= 0)
);

CREATE TABLE leads (
    lead_id           TEXT PRIMARY KEY,
    created_date      DATE NOT NULL,
    first_name        TEXT NOT NULL,
    last_name         TEXT NOT NULL,
    email             TEXT NOT NULL,
    phone             TEXT,
    company           TEXT NOT NULL,
    industry          TEXT,
    company_size      TEXT NOT NULL,
    seniority         TEXT NOT NULL,
    state             TEXT,
    channel           TEXT NOT NULL,
    campaign_id       TEXT NOT NULL REFERENCES campaigns,
    owner_rep_id      TEXT NOT NULL REFERENCES sales_reps,
    page_views        INTEGER NOT NULL CHECK (page_views >= 0),
    email_opens       INTEGER NOT NULL CHECK (email_opens >= 0),
    attended_webinar  SMALLINT NOT NULL CHECK (attended_webinar IN (0, 1)),
    requested_demo    SMALLINT NOT NULL CHECK (requested_demo IN (0, 1)),
    status            TEXT NOT NULL CHECK (status IN ('novo', 'em_qualificacao', 'descartado', 'convertido')),
    converted_date    DATE,
    -- convertido tem data, e só convertido tem data
    CHECK ((status = 'convertido') = (converted_date IS NOT NULL)),
    CHECK (converted_date IS NULL OR converted_date > created_date)
);

CREATE TABLE accounts (
    account_id      TEXT PRIMARY KEY,
    source_lead_id  TEXT NOT NULL UNIQUE REFERENCES leads,
    name            TEXT NOT NULL,
    industry        TEXT,
    company_size    TEXT NOT NULL,
    employees       INTEGER NOT NULL CHECK (employees > 0),
    city            TEXT,
    state           TEXT,
    owner_rep_id    TEXT NOT NULL REFERENCES sales_reps,
    created_date    DATE NOT NULL
);

CREATE TABLE contacts (
    contact_id    TEXT PRIMARY KEY,
    account_id    TEXT NOT NULL REFERENCES accounts,
    first_name    TEXT NOT NULL,
    last_name     TEXT NOT NULL,
    email         TEXT NOT NULL,
    phone         TEXT,
    seniority     TEXT,
    is_primary    BOOLEAN NOT NULL,
    created_date  DATE NOT NULL
);

CREATE TABLE opportunities (
    opportunity_id       TEXT PRIMARY KEY,
    account_id           TEXT NOT NULL REFERENCES accounts,
    rep_id               TEXT NOT NULL REFERENCES sales_reps,
    type                 TEXT NOT NULL CHECK (type IN ('novo_negocio', 'expansao')),
    created_date         DATE NOT NULL,
    stage                TEXT NOT NULL CHECK (stage IN ('Qualificação', 'Descoberta', 'Proposta',
                                                        'Negociação', 'Fechada Ganha', 'Fechada Perdida')),
    expected_close_date  DATE NOT NULL,
    closed_date          DATE,
    amount               NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
    loss_reason          TEXT,
    -- fechada tem data de fechamento; aberta não
    CHECK ((stage LIKE 'Fechada%') = (closed_date IS NOT NULL)),
    CHECK ((stage = 'Fechada Perdida') = (loss_reason IS NOT NULL)),
    CHECK (closed_date IS NULL OR closed_date > created_date)
);

CREATE TABLE opportunity_stage_history (
    opportunity_id  TEXT NOT NULL REFERENCES opportunities,
    stage           TEXT NOT NULL,
    entered_date    DATE NOT NULL,
    PRIMARY KEY (opportunity_id, stage)
);

CREATE TABLE opportunity_line_items (
    line_item_id    TEXT PRIMARY KEY,
    opportunity_id  TEXT NOT NULL REFERENCES opportunities,
    product_id      TEXT NOT NULL REFERENCES products,
    monthly_price   NUMERIC(10, 2) NOT NULL CHECK (monthly_price > 0),
    discount        NUMERIC(4, 2) NOT NULL CHECK (discount BETWEEN 0 AND 0.5)
);

CREATE TABLE subscriptions (
    subscription_id  TEXT PRIMARY KEY,
    account_id       TEXT NOT NULL REFERENCES accounts,
    product_id       TEXT NOT NULL REFERENCES products,
    opportunity_id   TEXT NOT NULL REFERENCES opportunities,
    start_date       DATE NOT NULL,
    end_date         DATE,
    mrr              NUMERIC(10, 2) NOT NULL CHECK (mrr > 0),
    status           TEXT NOT NULL CHECK (status IN ('ativa', 'cancelada')),
    CHECK ((status = 'cancelada') = (end_date IS NOT NULL)),
    CHECK (end_date IS NULL OR end_date > start_date)
);

CREATE TABLE invoices (
    invoice_id    TEXT PRIMARY KEY,
    account_id    TEXT NOT NULL REFERENCES accounts,
    invoice_date  DATE NOT NULL,
    amount        NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
    status        TEXT NOT NULL CHECK (status IN ('paga', 'paga_com_atraso')),
    UNIQUE (account_id, invoice_date)  -- uma fatura por cliente por mês
);

CREATE TABLE tickets (
    ticket_id    TEXT PRIMARY KEY,
    account_id   TEXT NOT NULL REFERENCES accounts,
    opened_at    TIMESTAMP NOT NULL,
    closed_at    TIMESTAMP,
    category     TEXT NOT NULL,
    priority     TEXT NOT NULL CHECK (priority IN ('baixa', 'média', 'alta', 'urgente')),
    subject      TEXT NOT NULL,
    description  TEXT NOT NULL,
    status       TEXT NOT NULL CHECK (status IN ('resolvido', 'aberto')),
    csat         SMALLINT CHECK (csat BETWEEN 1 AND 5),
    CHECK ((status = 'resolvido') = (closed_at IS NOT NULL)),
    CHECK (closed_at IS NULL OR closed_at >= opened_at)
);

CREATE TABLE reviews (
    review_id    TEXT PRIMARY KEY,
    account_id   TEXT NOT NULL REFERENCES accounts,
    review_date  DATE NOT NULL,
    rating       SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    text         TEXT NOT NULL
);
