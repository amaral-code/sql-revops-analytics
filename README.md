[English](README.en.md)

[![CI](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml/badge.svg)](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml)

# SQL RevOps Analytics

25 perguntas de negócio de uma SaaS B2B respondidas em SQL, sobre os dados da NovaTech no PostgreSQL (Supabase). Cada consulta traz a pergunta, por que ela importa, a técnica usada e um teste que confere a resposta.

## Em resumo

- **25 consultas** em cinco áreas: funil e vendas, receita, clientes, marketing e suporte.
- **SQL de analista:** CTE, window functions (`LAG`, `LEAD`, `RANK`, `ROW_NUMBER`, `FIRST_VALUE`, médias móveis), `FILTER`, `GROUPING SETS`, `ROLLUP`, `LATERAL`, percentis e coortes.
- **Respostas conferidas:** 8 resultados do SQL são recalculados em pandas e comparados por teste; o CI regera as respostas num PostgreSQL limpo e falha se divergirem.
- **Banco que se defende:** 13 chaves primárias, 16 estrangeiras e 32 regras `CHECK`.
- **Todas as respostas** estão em [RESPOSTAS.md](RESPOSTAS.md), com o SQL e o resultado.

## O que os dados mostram (seed 42)

| Área | Achado | Consulta |
| --- | --- | --- |
| Funil | 36,9% das oportunidades chegam a Fechada Ganha; a maior perda é de Proposta para Negociação, onde só 74,0% passam | [02](consultas/02_funil_por_etapa.sql) |
| Vendas | Ciclo mediano de 47 dias, p90 de 72 | [03](consultas/03_ciclo_de_venda.sql) |
| Vendas | Win rate vai de 22,5% a 51,3% entre vendedores; a média do time é 38,8% | [04](consultas/04_win_rate_por_vendedor.sql) |
| Pipeline | Cobertura de 1,62 (0,91 ponderada pela chance de ganhar), abaixo da regra de bolso de 3 | [08](consultas/08_cobertura_de_pipeline.sql) |
| Receita | MRR de R$ 928.579 em nov 2026: +3,5% no mês e +55,0% em um ano | [11](consultas/11_crescimento_mom_yoy.sql) |
| Receita | Faturamento de 2026 até novembro: R$ 8,54 milhões, 54,5% acima do mesmo período de 2025 | [13](consultas/13_receita_acumulada_no_ano.sql) |
| Receita | Os planos Enterprise e Pro somam 58,3% do MRR | [14](consultas/14_mix_de_produtos_no_mrr.sql) |
| Clientes | Um cliente Enterprise vale R$ 220.794 em receita na vida; um Starter, R$ 59.117 | [17](consultas/17_ltv_por_plano.sql) |
| Clientes | 20,3% dos clientes compram de novo, em mediana 196,5 dias depois da primeira venda | [20](consultas/20_expansao_da_base.sql) |
| Cross-sell | 82,8% de quem tem Enterprise também tem Suporte Premium (lift 2,80) | [21](consultas/21_cross_sell_pares.sql) |
| Marketing | Indicação conquista cliente por R$ 351; evento, por R$ 11.121 (32 vezes mais) | [22](consultas/22_cac_por_canal.sql) |
| Suporte | Ticket urgente demora mais que o de baixa prioridade: mediana de 11,7 h contra 8,9 h | [24](consultas/24_sla_de_suporte.sql) |
| Suporte | CSAT de quem cancelou: 3,19; de quem ficou: 3,61 | [25](consultas/25_satisfacao_e_churn.sql) |

## As 25 perguntas

| # | Pergunta | Técnica principal |
| --- | --- | --- |
| [01](consultas/01_conversao_por_safra.sql) | A conversão de lead em cliente está melhorando ao longo do tempo? | coorte por safra, média móvel |
| [02](consultas/02_funil_por_etapa.sql) | Onde as oportunidades se perdem no funil, e quanto tempo ficam em cada etapa? | `LEAD`, `FIRST_VALUE`, `LAG` |
| [03](consultas/03_ciclo_de_venda.sql) | Quanto tempo leva para fechar uma venda? | `PERCENTILE_CONT`, `GROUPING SETS` |
| [04](consultas/04_win_rate_por_vendedor.sql) | Quais vendedores convertem mais, comparados ao time? | `RANK`, `SUM() OVER ()` |
| [05](consultas/05_top3_vendedores_por_trimestre.sql) | Quem foram os 3 maiores vendedores de cada trimestre? | top N com `ROW_NUMBER` |
| [06](consultas/06_motivos_de_perda.sql) | Por que perdemos negócios, e em que etapa? | `ARRAY_AGG` ordenado, pivô com `FILTER` |
| [07](consultas/07_preco_e_desconto_por_produto.sql) | Quanto desconto damos em cada produto? | junção de três tabelas |
| [08](consultas/08_cobertura_de_pipeline.sql) | O pipeline aberto sustenta o ritmo de vendas? | probabilidade por etapa, `ROLLUP` |
| [09](consultas/09_velocidade_de_vendas.sql) | Quanto o funil gera de valor por dia? | velocidade de vendas por safra |
| [10](consultas/10_mrr_e_media_movel.sql) | Como o MRR evoluiu, sem o ruído mês a mês? | média móvel com `ROWS` |
| [11](consultas/11_crescimento_mom_yoy.sql) | Quanto o MRR cresce no mês e no ano? | `LAG(x, 12)`, `WINDOW` |
| [12](consultas/12_movimentos_de_mrr.sql) | De onde vem o crescimento do MRR: novo, expansão ou perda? | `UNION ALL`, soma acumulada |
| [13](consultas/13_receita_acumulada_no_ano.sql) | Quanto já faturamos no ano, contra o ano passado? | `SUM() OVER (PARTITION BY ano)`, autojunção |
| [14](consultas/14_mix_de_produtos_no_mrr.sql) | Quais produtos sustentam o MRR? | Pareto com `SUM(SUM()) OVER` |
| [15](consultas/15_coorte_de_retencao.sql) | Quantos clientes de cada turma seguem pagando após 3, 6, 12 e 24 meses? | coorte com `age()` |
| [16](consultas/16_churn_mensal.sql) | Que fração dos clientes cancela por mês? | base do mês anterior com `LAG` |
| [17](consultas/17_ltv_por_plano.sql) | Quanto vale um cliente de cada plano? | `DISTINCT ON` |
| [18](consultas/18_clientes_em_risco.sql) | Para quais clientes o time de sucesso deve ligar esta semana? | `LEFT JOIN LATERAL` |
| [19](consultas/19_retencao_por_porte.sql) | Empresas pequenas cancelam mais que as grandes? | percentil com `FILTER` |
| [20](consultas/20_expansao_da_base.sql) | Quantos clientes compram de novo, e quando? | `GROUPING SETS` |
| [21](consultas/21_cross_sell_pares.sql) | Quem tem o produto A costuma ter o B? | análise de cesta: confiança e lift |
| [22](consultas/22_cac_por_canal.sql) | Quanto custa conquistar um cliente em cada canal? | CAC com `RANK` |
| [23](consultas/23_payback_por_canal.sql) | Em quantos meses cada canal se paga? | janela de 12 meses por cliente |
| [24](consultas/24_sla_de_suporte.sql) | O suporte resolve mais rápido o que é urgente? | percentis sobre `INTERVAL` |
| [25](consultas/25_satisfacao_e_churn.sql) | Que ticket deixa o cliente insatisfeito, e isso antecede o cancelamento? | `ROLLUP`, `FILTER` |

## Como rodar

Os dados vêm do [gerador do projeto 01](https://github.com/amaral-code/novatech-data-generator), instalado na versão v1.1.0. A mesma seed gera o mesmo banco em qualquer máquina.

```bash
python -m venv .venv
.venv\Scripts\activate          # Linux e macOS: source .venv/bin/activate
pip install -r requirements.txt
copy .env.example .env          # preencha com os dados do seu PostgreSQL
python carregar.py              # cria o esquema e carrega 37.747 linhas
python responder.py             # roda as 25 consultas
python responder.py 08 18       # só algumas
python responder.py --markdown  # regera RESPOSTAS.md
pytest                          # 39 testes
```

Funciona com qualquer PostgreSQL 15 ou mais novo. No Supabase, use a conexão **Session pooler**. As tabelas ficam no esquema `novatech`, fora do `public`, e por isso não aparecem na API automática do Supabase.

## Qualidade

- **39 testes:** as 25 consultas rodam; 8 respostas são recalculadas em pandas e comparadas; o banco recusa oportunidade fechada sem data, nota fora de 1 a 5, contato sem conta e fatura duplicada.
- **CI:** cada push sobe um PostgreSQL 17 descartável, carrega a seed 42, roda os testes e regera o `RESPOSTAS.md`. Se o arquivo publicado divergir, o CI falha.
- **Duas contas que se confirmam:** o MRR somado pelos movimentos (consulta 12) e pelas assinaturas ativas (consulta 14) dá o mesmo R$ 929.329.

## Desempenho

O PostgreSQL indexa sozinho a chave primária, mas não a estrangeira. Com 7 índices nas chaves usadas em junção ([02_indices.sql](esquema/02_indices.sql)), medidos com `EXPLAIN ANALYZE` no Supabase (mediana de 7 execuções):

| Consulta | Sem índice | Com índice |
| --- | --- | --- |
| 18, clientes em risco (3 buscas `LATERAL` por cliente) | 59,7 ms | 4,0 ms (14,8 vezes) |
| 15, 21 e 23 (agregam a tabela inteira) | sem mudança | sem mudança |

Índice ajuda quando a consulta busca poucas linhas de cada vez; quando ela lê tudo para agregar, não muda nada.

## Limitações

- Os dados são sintéticos, e os padrões foram **programados** no gerador. As consultas demonstram método, não um achado sobre o mercado.
- **CAC e payback** só contam mídia e eventos, sem o custo do time de vendas, que o banco não tem. Por isso o payback sai em meses, e não em anos como numa SaaS real. A comparação entre canais continua válida; o valor absoluto, não.
- **Motivos de perda** (consulta 06) aparecem distribuídos por igual entre as etapas, porque o gerador sorteia o motivo ao acaso.
- **Porte 1000+** (consulta 19) tem só 30 clientes: o churn mais alto ali pode ser acaso.
- A data de corte é 30/11/2026, o fim do período gerado.

## Tecnologias

SQL (PostgreSQL 17, Supabase), Python 3.11, psycopg 3, pandas, pytest, GitHub Actions.
