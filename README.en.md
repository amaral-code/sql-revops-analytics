[Português](README.md)

[![CI](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml/badge.svg)](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml) [![Release](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/release.yml/badge.svg)](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/release.yml) [![Versão](https://img.shields.io/github/v/release/amaral-code/sql-revops-analytics)](https://github.com/amaral-code/sql-revops-analytics/releases)

# SQL RevOps Analytics

27 business questions of a B2B SaaS answered in SQL, on NovaTech data in PostgreSQL (Supabase). Each query carries the question, why it matters, the technique used and a test that checks the answer. Queries, comments and answers are in Brazilian Portuguese.

## One-minute pitch

27 recurring B2B SaaS questions answered in plain SQL on PostgreSQL, with a self-defending schema, 8 cross-table quality checks each proven by a planted error, a cleaning view measured against an answer key, and views as the contract with the dashboard. **What went wrong:** the cleaning that scored 100% on the generator's answer key scored **0 of 7** on real-form dirt the generator never produces (tab, line break and non-breaking space in e-mails, landline phones, blank industry); a duplicate with a trailing tab passed as a new lead. Fixed: 7 of 7, answer key still 100%. Also measured: no errors across 11 seeds, and linear growth with 10x more data (slowest query 1.1 s). "MRR" now has two named definitions, billed and contracted, which differ by at most 1.06%. Decisions and alternatives in `docs/decisoes.md`, incident steps in `docs/runbook.md`. 73 tests.

## At a glance

- **27 queries** across five areas: funnel and sales, revenue, customers, marketing and support.
- **Data quality in SQL:** 8 cross-table checks (invoices match contracts, the funnel never skips a stage), each proven by a planted error.
- **Data cleaning in SQL:** 8,400 dirty leads cleaned by a view, with precision and recall measured against an answer key.
- **A view layer** ready for the dashboard: one row per customer, per opportunity and per month.
- **Analyst-grade SQL:** CTEs, window functions (`LAG`, `LEAD`, `RANK`, `ROW_NUMBER`, `FIRST_VALUE`, moving averages), `FILTER`, `GROUPING SETS`, `ROLLUP`, `LATERAL`, `NTILE`, percentiles, cohorts and `regexp_replace`.
- **Checked answers:** 8 SQL results are recomputed in pandas and compared by tests; CI regenerates the answers on a clean PostgreSQL and fails if they differ.
- **A database that defends itself:** 13 primary keys, 16 foreign keys and 32 `CHECK` rules.
- **Every answer** is in [RESPOSTAS.md](RESPOSTAS.md), with the SQL and the result.

## Architecture

```mermaid
flowchart LR
    G["novatech generator v1.1.0<br/>(project 01)"] -->|COPY| N[("novatech schema<br/>13 tables<br/>PK, FK and CHECK")]
    G -->|COPY| B[("bruto schema<br/>8,400 dirty leads<br/>and answer key")]
    B --> L["leads_limpos view<br/>measured cleaning"]
    N --> C["27 business<br/>queries"]
    N --> Q["8 data quality<br/>checks"]
    N --> V["views vw_clientes,<br/>vw_oportunidades,<br/>vw_mrr_mensal"]
    C --> R["RESPOSTAS.md"]
    V --> T["Tableau dashboard<br/>(project 10)"]
```

The `novatech` schema is the trusted source: only data that passes the constraints gets in. `bruto` accepts any text, like a web form, and cleaning happens in a view measured against the answer key. The views are the contract with downstream consumers, such as the dashboard.

## What the data shows (seed 42)

| Area | Finding | Query |
| --- | --- | --- |
| Funnel | 36.9% of opportunities reach Closed Won; the biggest drop is Proposal to Negotiation, where only 74.0% move on | [02](consultas/02_funil_por_etapa.sql) |
| Sales | Median sales cycle of 47 days, p90 of 72 | [03](consultas/03_ciclo_de_venda.sql) |
| Sales | Win rate ranges from 22.5% to 51.3% across reps; team average is 38.8% | [04](consultas/04_win_rate_por_vendedor.sql) |
| Pipeline | Coverage of 1.62 (0.91 weighted by win probability), below the 3x rule of thumb | [08](consultas/08_cobertura_de_pipeline.sql) |
| Revenue | MRR of R$ 928,579 in Nov 2026: +3.5% month over month, +55.0% year over year | [11](consultas/11_crescimento_mom_yoy.sql) |
| Revenue | 2026 revenue through November: R$ 8.54 million, 54.5% above the same period of 2025 | [13](consultas/13_receita_acumulada_no_ano.sql) |
| Revenue | Enterprise and Pro plans are 58.3% of MRR | [14](consultas/14_mix_de_produtos_no_mrr.sql) |
| Retention | NRR of 89.2% and GRR of 84.8%: last year's base brings 89.2% of its revenue today, so growth comes from new customers | [26](consultas/26_nrr_e_grr.sql) |
| Revenue | The top 10% of customers make 24.1% of MRR; the top 30%, 56.2% | [27](consultas/27_concentracao_de_receita.sql) |
| Customers | An Enterprise customer is worth R$ 220,794 in lifetime revenue; a Starter, R$ 59,117 | [17](consultas/17_ltv_por_plano.sql) |
| Customers | 20.3% of customers buy again, a median of 196.5 days after the first sale | [20](consultas/20_expansao_da_base.sql) |
| Cross-sell | 82.8% of Enterprise customers also have Premium Support (lift 2.80) | [21](consultas/21_cross_sell_pares.sql) |
| Marketing | Referrals acquire a customer for R$ 351; events, for R$ 11,121 (32x more) | [22](consultas/22_cac_por_canal.sql) |
| Support | Urgent tickets take longer than low-priority ones: median 11.7 h vs 8.9 h | [24](consultas/24_sla_de_suporte.sql) |
| Support | CSAT of churned customers: 3.19; of retained ones: 3.61 | [25](consultas/25_satisfacao_e_churn.sql) |

## How to run

Data comes from the [project 01 generator](https://github.com/amaral-code/novatech-data-generator), pinned to v1.1.0. The same seed builds the same database on any machine.

```bash
python -m venv .venv
.venv\Scripts\activate          # Linux and macOS: source .venv/bin/activate
pip install -r requirements.txt
copy .env.example .env          # fill in your PostgreSQL connection
python carregar.py              # creates the schema and loads 37,747 rows
python responder.py             # runs the 27 queries
python responder.py 08 18       # just some
python responder.py --markdown  # regenerates RESPOSTAS.md
pytest                          # 73 tests
```

Works with any PostgreSQL 15 or newer. On Supabase, use the **Session pooler** connection. Tables live in the `novatech` schema, outside `public`, so they stay out of Supabase's automatic API.

## Data quality and cleaning

- **8 checks** in [`qualidade/`](qualidade) return the rows that break a cross-table rule (opportunity value equals its line items, no billing gaps, nothing after churn, one primary contact per account, every invoice reconciles with active subscriptions). All return zero rows on seed 42, and each is tested against a planted error.
- **Cleaning:** the 8,400 dirty leads from project 01 load into a text-only `bruto` schema; the view [`bruto.leads_limpos`](esquema/04_leads_limpos.sql) normalizes emails, removes duplicates with `FIRST_VALUE`, standardizes phones in five formats with `regexp_replace` and flags what cannot be fixed. Against the answer key it finds all 2,960 issues with 100% precision and recall. The generator's dirt follows known patterns; real data would score lower, and the method is the same.
- **Views:** [`05_views.sql`](esquema/05_views.sql) builds `vw_clientes`, `vw_oportunidades` (one boolean column per funnel stage) and `vw_mrr_mensal` for the [project 10 dashboard](https://github.com/amaral-code/tableau-sales-funnel).

## Quality

- **73 tests:** all 27 queries run; 10 answers are recomputed in pandas and compared; quality checks, cleaning and views are verified; the database rejects a closed deal with no close date, a rating outside 1 to 5, a contact with no account and a duplicate monthly invoice.
- **CI:** every push starts a throwaway PostgreSQL 17, loads seed 42, runs the tests and regenerates `RESPOSTAS.md`. If the published file differs, CI fails.
- **Two calculations that agree:** MRR summed from movements (query 12) and from active subscriptions (query 14) give the same R$ 929,329.

## Performance

PostgreSQL indexes primary keys automatically, but not foreign keys. With 7 indexes on the foreign keys used in joins ([02_indices.sql](esquema/02_indices.sql)), measured with `EXPLAIN ANALYZE` on Supabase (median of 7 runs):

| Query | Without index | With index |
| --- | --- | --- |
| 18, customers at risk (3 `LATERAL` lookups per customer) | 59.7 ms | 4.0 ms (14.8x) |
| 15, 21 and 23 (aggregate the whole table) | no change | no change |

An index helps when the query fetches a few rows at a time; when it reads everything to aggregate, nothing changes.

## Limitations

- The data is synthetic and its patterns were **programmed** into the generator. The queries show method, not a market insight.
- **CAC and payback** only count media and events, with no sales team cost, which the database does not have. That is why payback comes out in months rather than years as in a real SaaS. Comparing channels is still valid; the absolute value is not.
- **Loss reasons** (query 06) are spread evenly across stages, because the generator draws the reason at random.
- **1000+ company size** (query 19) has only 30 customers: its higher churn may be chance.
- The cutoff date is 2026-11-30, the end of the generated period.

## Stack

SQL (PostgreSQL 17, Supabase), Python 3.11, psycopg 3, pandas, pytest, GitHub Actions.
