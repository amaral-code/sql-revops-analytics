[Português](README.md)

[![CI](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml/badge.svg)](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml)

# SQL RevOps Analytics

25 business questions of a B2B SaaS answered in SQL, on NovaTech data in PostgreSQL (Supabase). Each query carries the question, why it matters, the technique used and a test that checks the answer. Queries, comments and answers are in Brazilian Portuguese.

## At a glance

- **25 queries** across five areas: funnel and sales, revenue, customers, marketing and support.
- **Analyst-grade SQL:** CTEs, window functions (`LAG`, `LEAD`, `RANK`, `ROW_NUMBER`, `FIRST_VALUE`, moving averages), `FILTER`, `GROUPING SETS`, `ROLLUP`, `LATERAL`, percentiles and cohorts.
- **Checked answers:** 8 SQL results are recomputed in pandas and compared by tests; CI regenerates the answers on a clean PostgreSQL and fails if they differ.
- **A database that defends itself:** 13 primary keys, 16 foreign keys and 32 `CHECK` rules.
- **Every answer** is in [RESPOSTAS.md](RESPOSTAS.md), with the SQL and the result.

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
python responder.py             # runs the 25 queries
python responder.py 08 18       # just some
python responder.py --markdown  # regenerates RESPOSTAS.md
pytest                          # 39 tests
```

Works with any PostgreSQL 15 or newer. On Supabase, use the **Session pooler** connection. Tables live in the `novatech` schema, outside `public`, so they stay out of Supabase's automatic API.

## Quality

- **39 tests:** all 25 queries run; 8 answers are recomputed in pandas and compared; the database rejects a closed deal with no close date, a rating outside 1 to 5, a contact with no account and a duplicate monthly invoice.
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
