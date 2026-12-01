# Respostas

Gerado por `python responder.py --markdown` com os dados da seed 42. Cada seção traz a pergunta, o SQL e o resultado.

## 01. A conversão de lead em cliente está melhorando ao longo do tempo?

[`01_conversao_por_safra.sql`](consultas/01_conversao_por_safra.sql)

```sql
-- Pergunta: a conversão de lead em cliente está melhorando ao longo do tempo?
-- Por que importa: a taxa geral esconde a tendência. Por safra (trimestre de
-- entrada do lead) dá para ver se marketing e vendas estão evoluindo.
-- Técnica: coorte por safra, FILTER, média móvel com AVG OVER (ROWS).
-- Cuidado: lead recente ainda pode converter. Só entram safras com 90 dias
-- de maturação depois do fim do trimestre, senão as últimas parecem piores.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia  -- fim do período gerado pelo novatech
),
safras AS (
    SELECT
        date_trunc('quarter', created_date)::date        AS safra,
        COUNT(*)                                         AS leads,
        COUNT(*) FILTER (WHERE status = 'convertido')    AS convertidos
    FROM leads
    GROUP BY 1
)
SELECT
    to_char(s.safra, 'YYYY') || ' T' || extract(quarter FROM s.safra) AS safra,
    s.leads,
    s.convertidos,
    ROUND(100.0 * s.convertidos / s.leads, 1)                         AS conversao_pct,
    ROUND(AVG(100.0 * s.convertidos / s.leads)
          OVER (ORDER BY s.safra ROWS BETWEEN 3 PRECEDING AND CURRENT ROW), 1) AS media_movel_4t_pct
FROM safras AS s
CROSS JOIN corte AS c
WHERE s.safra + INTERVAL '3 months 90 days' <= c.dia
ORDER BY s.safra;
```

| safra | leads | convertidos | conversao_pct | media_movel_4t_pct |
| --- | --- | --- | --- | --- |
| 2023 T1 | 307 | 75 | 24,4 | 24,4 |
| 2023 T2 | 364 | 92 | 25,3 | 24,9 |
| 2023 T3 | 398 | 75 | 18,8 | 22,8 |
| 2023 T4 | 336 | 68 | 20,2 | 22,2 |
| 2024 T1 | 364 | 68 | 18,7 | 20,8 |
| 2024 T2 | 452 | 100 | 22,1 | 20,0 |
| 2024 T3 | 493 | 112 | 22,7 | 20,9 |
| 2024 T4 | 441 | 97 | 22,0 | 21,4 |
| 2025 T1 | 494 | 109 | 22,1 | 22,2 |
| 2025 T2 | 528 | 93 | 17,6 | 21,1 |
| 2025 T3 | 564 | 115 | 20,4 | 20,5 |
| 2025 T4 | 582 | 117 | 20,1 | 20,0 |
| 2026 T1 | 609 | 108 | 17,7 | 19,0 |
| 2026 T2 | 715 | 160 | 22,4 | 20,2 |

## 02. Onde as oportunidades se perdem no funil, e quanto tempo ficam em cada etapa?

[`02_funil_por_etapa.sql`](consultas/02_funil_por_etapa.sql)

```sql
-- Pergunta: onde as oportunidades se perdem no funil, e quanto tempo ficam em cada etapa?
-- Por que importa: mostra a etapa que mais trava receita e onde treinar o time.
-- Técnica: VALUES para ordenar etapas, LEAD para a data de saída da etapa,
-- PERCENTILE_CONT, FIRST_VALUE e LAG.
WITH etapas (etapa, ordem) AS (
    VALUES ('Qualificação', 1), ('Descoberta', 2), ('Proposta', 3),
           ('Negociação', 4), ('Fechada Ganha', 5)
),
passagens AS (
    -- a saída de uma etapa é a entrada da seguinte, inclusive "Fechada Perdida"
    SELECT
        stage,
        entered_date,
        LEAD(entered_date) OVER (PARTITION BY opportunity_id ORDER BY entered_date) AS saida
    FROM opportunity_stage_history
),
por_etapa AS (
    SELECT
        e.etapa,
        e.ordem,
        COUNT(p.stage)                                                        AS chegaram,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY p.saida - p.entered_date) AS mediana_dias
    FROM etapas AS e
    LEFT JOIN passagens AS p ON p.stage = e.etapa
    GROUP BY e.etapa, e.ordem
)
SELECT
    etapa,
    chegaram,
    ROUND(100.0 * chegaram / FIRST_VALUE(chegaram) OVER (ORDER BY ordem), 1) AS da_primeira_pct,
    ROUND(100.0 * chegaram / LAG(chegaram) OVER (ORDER BY ordem), 1)         AS da_anterior_pct,
    mediana_dias                                                             AS mediana_dias_na_etapa
FROM por_etapa
ORDER BY ordem;
```

| etapa | chegaram | da_primeira_pct | da_anterior_pct | mediana_dias_na_etapa |
| --- | --- | --- | --- | --- |
| Qualificação | 1.894 | 100,0 | sem dado | 11 |
| Descoberta | 1.514 | 79,9 | 79,9 | 10 |
| Proposta | 1.185 | 62,6 | 78,3 | 10 |
| Negociação | 877 | 46,3 | 74,0 | 10 |
| Fechada Ganha | 699 | 36,9 | 79,7 | sem dado |

## 03. Quanto tempo leva para fechar uma venda, e isso mudou com os anos?

[`03_ciclo_de_venda.sql`](consultas/03_ciclo_de_venda.sql)

```sql
-- Pergunta: quanto tempo leva para fechar uma venda, e isso mudou com os anos?
-- Por que importa: o ciclo define quando a receita do pipeline vira caixa.
-- Técnica: PERCENTILE_CONT (mediana e p90), GROUPING SETS para subtotais.
SELECT
    type                                                                     AS tipo,
    COALESCE(extract(year FROM closed_date)::text, 'todos')                  AS ano,
    COUNT(*)                                                                 AS vendas_ganhas,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY closed_date - created_date)  AS mediana_dias,
    PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY closed_date - created_date)  AS p90_dias
FROM opportunities
WHERE stage = 'Fechada Ganha'
GROUP BY GROUPING SETS ((type, extract(year FROM closed_date)), (type))
ORDER BY tipo, ano;
```

| tipo | ano | vendas_ganhas | mediana_dias | p90_dias |
| --- | --- | --- | --- | --- |
| expansao | 2023 | 5 | 47 | 68 |
| expansao | 2024 | 28 | 48 | 66,5 |
| expansao | 2025 | 55 | 48 | 68,2 |
| expansao | 2026 | 49 | 44 | 74,6 |
| expansao | todos | 137 | 47 | 70,4 |
| novo_negocio | 2023 | 90 | 46,5 | 68,2 |
| novo_negocio | 2024 | 138 | 46,5 | 72,3 |
| novo_negocio | 2025 | 153 | 47 | 71,8 |
| novo_negocio | 2026 | 181 | 48 | 73 |
| novo_negocio | todos | 562 | 47 | 72 |

## 04. Quais vendedores convertem mais oportunidades, comparados ao time?

[`04_win_rate_por_vendedor.sql`](consultas/04_win_rate_por_vendedor.sql)

```sql
-- Pergunta: quais vendedores convertem mais oportunidades, comparados ao time?
-- Por que importa: separa quem precisa de treino de quem pode ensinar.
-- Técnica: FILTER, RANK, média do time com SUM OVER () e diferença em pontos percentuais.
WITH fechadas AS (
    SELECT
        rep_id,
        COUNT(*)                                                AS fechadas,
        COUNT(*) FILTER (WHERE stage = 'Fechada Ganha')         AS ganhas,
        SUM(amount) FILTER (WHERE stage = 'Fechada Ganha')      AS valor_anual_ganho
    FROM opportunities
    WHERE closed_date IS NOT NULL
    GROUP BY rep_id
)
SELECT
    RANK() OVER (ORDER BY 1.0 * f.ganhas / f.fechadas DESC)            AS posicao,
    r.name                                                             AS vendedor,
    r.region                                                           AS regiao,
    f.fechadas,
    f.ganhas,
    ROUND(100.0 * f.ganhas / f.fechadas, 1)                            AS win_rate_pct,
    ROUND(100.0 * f.ganhas / f.fechadas
          - 100.0 * SUM(f.ganhas) OVER () / SUM(f.fechadas) OVER (), 1) AS vs_time_pp,
    f.valor_anual_ganho
FROM fechadas AS f
JOIN sales_reps AS r USING (rep_id)
WHERE f.fechadas >= 30  -- abaixo disso a taxa oscila demais para comparar
ORDER BY posicao, vendedor;
```

| posicao | vendedor | regiao | fechadas | ganhas | win_rate_pct | vs_time_pp | valor_anual_ganho |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Helena da Mota | Nordeste | 113 | 58 | 51,3 | 12,5 | 1.076.202,00 |
| 2 | Emanuelly da Rocha | Nordeste | 113 | 57 | 50,4 | 11,6 | 1.332.282,00 |
| 3 | João Pimenta | Centro-Oeste | 135 | 61 | 45,2 | 6,4 | 1.348.968,00 |
| 4 | Anna Liz Campos | Sul | 138 | 62 | 44,9 | 6,1 | 1.204.998,00 |
| 5 | Ana Julia Jesus | Nordeste | 124 | 55 | 44,4 | 5,5 | 1.353.108,00 |
| 6 | José Miguel Pereira | Norte | 120 | 52 | 43,3 | 4,5 | 1.207.032,00 |
| 7 | Lunna Sampaio | Sul | 136 | 58 | 42,6 | 3,8 | 1.308.060,00 |
| 8 | Liz Fonseca | Norte | 129 | 49 | 38,0 | -0,8 | 1.241.178,00 |
| 9 | Asafe Almeida | Centro-Oeste | 111 | 41 | 36,9 | -1,9 | 1.038.678,00 |
| 10 | José Campos | Centro-Oeste | 95 | 34 | 35,8 | -3,0 | 855.498,00 |
| 11 | Erick Nunes | Norte | 119 | 41 | 34,5 | -4,4 | 1.138.614,00 |
| 12 | Benicio Sá | Centro-Oeste | 126 | 40 | 31,7 | -7,1 | 913.308,00 |
| 13 | João Pedro da Cruz | Nordeste | 103 | 30 | 29,1 | -9,7 | 657.270,00 |
| 14 | Arthur Miguel Gonçalves | Norte | 127 | 36 | 28,3 | -10,5 | 752.136,00 |
| 15 | Pietra Rezende | Norte | 111 | 25 | 22,5 | -16,3 | 497.154,00 |

## 05. Quem foram os 3 maiores vendedores de cada um dos últimos 4 trimestres?

[`05_top3_vendedores_por_trimestre.sql`](consultas/05_top3_vendedores_por_trimestre.sql)

```sql
-- Pergunta: quem foram os 3 maiores vendedores de cada um dos últimos 4 trimestres?
-- Por que importa: ranking recorrente para comissão e reconhecimento.
-- Técnica: ROW_NUMBER com PARTITION BY (top N por grupo), DENSE_RANK para
-- recência e participação no trimestre com SUM OVER (PARTITION BY).
WITH receita AS (
    SELECT
        date_trunc('quarter', closed_date)::date AS trimestre,
        rep_id,
        COUNT(*)                                 AS vendas,
        SUM(amount)                              AS valor_anual
    FROM opportunities
    WHERE stage = 'Fechada Ganha'
    GROUP BY 1, 2
),
ranqueado AS (
    SELECT
        receita.*,
        ROW_NUMBER() OVER (PARTITION BY trimestre ORDER BY valor_anual DESC, rep_id)  AS posicao,
        ROUND(100.0 * valor_anual / SUM(valor_anual) OVER (PARTITION BY trimestre), 1) AS participacao_pct,
        DENSE_RANK() OVER (ORDER BY trimestre DESC)                                    AS recencia
    FROM receita
)
SELECT
    to_char(k.trimestre, 'YYYY') || ' T' || extract(quarter FROM k.trimestre) AS trimestre,
    k.posicao,
    r.name AS vendedor,
    k.vendas,
    k.valor_anual,
    k.participacao_pct
FROM ranqueado AS k
JOIN sales_reps AS r USING (rep_id)
WHERE k.posicao <= 3 AND k.recencia <= 4
ORDER BY k.trimestre DESC, k.posicao;
```

| trimestre | posicao | vendedor | vendas | valor_anual | participacao_pct |
| --- | --- | --- | --- | --- | --- |
| 2026 T4 | 1 | Ana Julia Jesus | 4 | 114.558,00 | 13,6 |
| 2026 T4 | 2 | Arthur Miguel Gonçalves | 3 | 97.752,00 | 11,6 |
| 2026 T4 | 3 | João Pimenta | 4 | 84.846,00 | 10,1 |
| 2026 T3 | 1 | Ana Julia Jesus | 10 | 288.462,00 | 14,5 |
| 2026 T3 | 2 | Asafe Almeida | 6 | 176.364,00 | 8,9 |
| 2026 T3 | 3 | Erick Nunes | 6 | 172.980,00 | 8,7 |
| 2026 T2 | 1 | Liz Fonseca | 9 | 163.746,00 | 13,4 |
| 2026 T2 | 2 | Lunna Sampaio | 6 | 124.536,00 | 10,2 |
| 2026 T2 | 3 | Arthur Miguel Gonçalves | 4 | 119.508,00 | 9,8 |
| 2026 T1 | 1 | Emanuelly da Rocha | 5 | 179.922,00 | 16,1 |
| 2026 T1 | 2 | Helena da Mota | 4 | 135.210,00 | 12,1 |
| 2026 T1 | 3 | Anna Liz Campos | 4 | 122.610,00 | 11,0 |

## 06. Por que perdemos negócios, e em que etapa cada motivo aparece?

[`06_motivos_de_perda.sql`](consultas/06_motivos_de_perda.sql)

```sql
-- Pergunta: por que perdemos negócios, e em que etapa cada motivo aparece?
-- Por que importa: perder por preço na Negociação pede ação diferente de
-- perder por falta de resposta na Qualificação.
-- Técnica: ARRAY_AGG ordenado para a última etapa, pivô com FILTER,
-- participação com SUM(COUNT(*)) OVER ().
WITH ordem (etapa, n) AS (
    VALUES ('Qualificação', 1), ('Descoberta', 2), ('Proposta', 3), ('Negociação', 4)
),
ultima_etapa AS (
    SELECT
        h.opportunity_id,
        (ARRAY_AGG(h.stage ORDER BY o.n DESC))[1] AS etapa
    FROM opportunity_stage_history AS h
    JOIN ordem AS o ON o.etapa = h.stage
    GROUP BY h.opportunity_id
)
SELECT
    op.loss_reason                                       AS motivo,
    COUNT(*)                                             AS perdidas,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)   AS do_total_pct,
    COUNT(*) FILTER (WHERE u.etapa = 'Qualificação')     AS qualificacao,
    COUNT(*) FILTER (WHERE u.etapa = 'Descoberta')       AS descoberta,
    COUNT(*) FILTER (WHERE u.etapa = 'Proposta')         AS proposta,
    COUNT(*) FILTER (WHERE u.etapa = 'Negociação')       AS negociacao
FROM opportunities AS op
JOIN ultima_etapa AS u USING (opportunity_id)
WHERE op.stage = 'Fechada Perdida'
GROUP BY op.loss_reason
ORDER BY perdidas DESC;
```

| motivo | perdidas | do_total_pct | qualificacao | descoberta | proposta | negociacao |
| --- | --- | --- | --- | --- | --- | --- |
| sem resposta | 244 | 22,2 | 69 | 71 | 66 | 38 |
| preço | 236 | 21,4 | 84 | 68 | 55 | 29 |
| concorrente | 210 | 19,1 | 67 | 48 | 65 | 30 |
| sem orçamento | 206 | 18,7 | 69 | 56 | 47 | 34 |
| falta de funcionalidade | 205 | 18,6 | 67 | 60 | 48 | 30 |

## 07. Quanto desconto damos em cada produto, e quanto cada um traz de receita?

[`07_preco_e_desconto_por_produto.sql`](consultas/07_preco_e_desconto_por_produto.sql)

```sql
-- Pergunta: quanto desconto damos em cada produto, e quanto cada um traz de receita?
-- Por que importa: desconto alto em produto que vende sozinho é margem jogada fora.
-- Técnica: JOIN de três tabelas, média de booleano como percentual.
SELECT
    p.name                                          AS produto,
    p.category                                      AS categoria,
    COUNT(*)                                        AS itens_vendidos,
    p.monthly_price                                 AS preco_tabela,
    ROUND(AVG(li.monthly_price), 2)                 AS preco_medio_praticado,
    ROUND(100 * AVG(li.discount), 1)                AS desconto_medio_pct,
    ROUND(100.0 * AVG((li.discount > 0)::int), 1)   AS com_desconto_pct,
    ROUND(SUM(li.monthly_price) * 12)               AS valor_anual_contratado
FROM opportunity_line_items AS li
JOIN opportunities AS o USING (opportunity_id)
JOIN products AS p ON p.product_id = li.product_id
WHERE o.stage = 'Fechada Ganha'
GROUP BY p.product_id, p.name, p.category, p.monthly_price
ORDER BY valor_anual_contratado DESC;
```

| produto | categoria | itens_vendidos | preco_tabela | preco_medio_praticado | desconto_medio_pct | com_desconto_pct | valor_anual_contratado |
| --- | --- | --- | --- | --- | --- | --- | --- |
| NovaCRM Enterprise | plataforma | 122 | 3.900,00 | 3.776,93 | 3,2 | 41,0 | 5.529.420 |
| NovaCRM Pro | plataforma | 273 | 1.290,00 | 1.237,08 | 4,1 | 45,1 | 4.052.664 |
| Assistente IA | add-on | 128 | 890,00 | 855,23 | 3,9 | 41,4 | 1.313.640 |
| Analytics | add-on | 156 | 690,00 | 661,69 | 4,1 | 45,5 | 1.238.688 |
| Automação de Marketing | add-on | 123 | 750,00 | 712,80 | 5,0 | 51,2 | 1.052.100 |
| Suporte Premium | serviço | 166 | 550,00 | 527,80 | 4,0 | 44,6 | 1.051.380 |
| NovaCRM Starter | plataforma | 167 | 490,00 | 468,14 | 4,5 | 43,7 | 938.154 |
| API e Integrações | add-on | 154 | 420,00 | 405,00 | 3,6 | 43,5 | 748.440 |

## 08. O pipeline aberto é suficiente para manter o ritmo de vendas?

[`08_cobertura_de_pipeline.sql`](consultas/08_cobertura_de_pipeline.sql)

```sql
-- Pergunta: o pipeline aberto é suficiente para manter o ritmo de vendas?
-- Por que importa: cobertura é o primeiro número que a diretoria pede no
-- fechamento do trimestre. A regra de bolso é ter 3 vezes a meta em pipeline.
-- Definições: cobertura = pipeline aberto ÷ valor ganho por trimestre (média
-- dos últimos 12 meses). Ponderado = cada oportunidade vezes a chance histórica
-- de ganhar a partir da etapa em que está.
-- Técnica: probabilidade por etapa a partir do histórico, ROLLUP para o total.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
etapas (etapa, ordem) AS (
    VALUES ('Qualificação', 1), ('Descoberta', 2), ('Proposta', 3), ('Negociação', 4)
),
chance AS (
    -- entre as fechadas que passaram pela etapa, quantas foram ganhas
    SELECT h.stage AS etapa, AVG((o.stage = 'Fechada Ganha')::int) AS p_ganhar
    FROM opportunity_stage_history AS h
    JOIN opportunities AS o USING (opportunity_id)
    WHERE o.closed_date IS NOT NULL
    GROUP BY h.stage
),
ritmo AS (
    SELECT SUM(o.amount) / 4 AS ganho_por_trimestre
    FROM opportunities AS o
    CROSS JOIN corte AS c
    WHERE o.stage = 'Fechada Ganha' AND o.closed_date > c.dia - INTERVAL '12 months'
)
SELECT
    COALESCE(e.etapa, 'Total')                                          AS etapa,
    COUNT(*)                                                            AS abertas,
    ROUND(SUM(o.amount))                                                AS pipeline,
    -- na linha Total, a média ponderada pelo valor de cada oportunidade
    ROUND(100 * SUM(o.amount * ch.p_ganhar) / SUM(o.amount), 1)         AS chance_de_ganhar_pct,
    ROUND(SUM(o.amount * ch.p_ganhar))                                  AS pipeline_ponderado,
    ROUND(SUM(o.amount) / MAX(r.ganho_por_trimestre), 2)                AS cobertura,
    ROUND(SUM(o.amount * ch.p_ganhar) / MAX(r.ganho_por_trimestre), 2)  AS cobertura_ponderada
FROM opportunities AS o
JOIN etapas AS e ON e.etapa = o.stage
JOIN chance AS ch ON ch.etapa = o.stage
CROSS JOIN ritmo AS r
WHERE o.closed_date IS NULL
GROUP BY ROLLUP ((e.ordem, e.etapa))
ORDER BY e.ordem NULLS LAST;
```

| etapa | abertas | pipeline | chance_de_ganhar_pct | pipeline_ponderado | cobertura | cobertura_ponderada |
| --- | --- | --- | --- | --- | --- | --- |
| Qualificação | 24 | 548.052 | 38,8 | 212.827 | 0,39 | 0,15 |
| Descoberta | 26 | 645.330 | 48,4 | 312.386 | 0,45 | 0,22 |
| Proposta | 27 | 636.636 | 61,3 | 390.016 | 0,45 | 0,27 |
| Negociação | 17 | 463.902 | 81,3 | 377.055 | 0,33 | 0,27 |
| Total | 94 | 2.293.920 | 56,3 | 1.292.285 | 1,62 | 0,91 |

## 09. Quanto o funil gera de valor por dia, e o que puxa esse número?

[`09_velocidade_de_vendas.sql`](consultas/09_velocidade_de_vendas.sql)

```sql
-- Pergunta: quanto o funil gera de valor por dia, e o que puxa esse número?
-- Por que importa: velocidade de vendas decompõe a receita em quatro
-- alavancas (volume, taxa de ganho, ticket e ciclo) e mostra qual mexer.
-- Definição: velocidade = oportunidades × win rate × ticket médio ÷ ciclo médio (dias).
-- Técnica: métricas por safra de criação com FILTER. Só safras com 6 meses de
-- maturação depois do fim do trimestre, porque as recentes ainda estão abertas.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
safras AS (
    SELECT
        date_trunc('quarter', created_date)::date                                    AS safra,
        COUNT(*)                                                                     AS oportunidades,
        AVG((stage = 'Fechada Ganha')::int) FILTER (WHERE closed_date IS NOT NULL)   AS win_rate,
        AVG(amount) FILTER (WHERE stage = 'Fechada Ganha')                           AS ticket,
        AVG(closed_date - created_date) FILTER (WHERE stage = 'Fechada Ganha')       AS ciclo
    FROM opportunities
    GROUP BY 1
)
SELECT
    to_char(s.safra, 'YYYY') || ' T' || extract(quarter FROM s.safra) AS safra,
    s.oportunidades,
    ROUND(100 * s.win_rate, 1)                                        AS win_rate_pct,
    ROUND(s.ticket)                                                   AS ticket_medio,
    ROUND(s.ciclo, 1)                                                 AS ciclo_dias,
    ROUND(s.oportunidades * s.win_rate * s.ticket / s.ciclo)          AS velocidade_por_dia
FROM safras AS s
CROSS JOIN corte AS c
WHERE s.safra + INTERVAL '9 months' <= c.dia
ORDER BY s.safra;
```

| safra | oportunidades | win_rate_pct | ticket_medio | ciclo_dias | velocidade_por_dia |
| --- | --- | --- | --- | --- | --- |
| 2023 T1 | 51 | 43,1 | 36.875 | 54,7 | 14.836 |
| 2023 T2 | 103 | 35,0 | 20.945 | 48,3 | 15.618 |
| 2023 T3 | 70 | 27,1 | 31.874 | 45,9 | 13.180 |
| 2023 T4 | 92 | 34,8 | 20.301 | 50,1 | 12.976 |
| 2024 T1 | 73 | 49,3 | 21.742 | 43,9 | 17.811 |
| 2024 T2 | 96 | 38,5 | 22.666 | 52,9 | 15.856 |
| 2024 T3 | 129 | 42,6 | 21.337 | 52,5 | 22.349 |
| 2024 T4 | 115 | 40,9 | 25.861 | 50,1 | 24.268 |
| 2025 T1 | 127 | 37,0 | 21.498 | 51,6 | 19.567 |
| 2025 T2 | 123 | 48,8 | 22.417 | 48,2 | 27.895 |
| 2025 T3 | 126 | 40,5 | 19.834 | 51,5 | 19.638 |
| 2025 T4 | 148 | 38,5 | 22.764 | 46,7 | 27.784 |
| 2026 T1 | 112 | 41,1 | 23.015 | 52,0 | 20.351 |

## 10. Como o MRR evoluiu, sem o ruído de mês a mês?

[`10_mrr_e_media_movel.sql`](consultas/10_mrr_e_media_movel.sql)

```sql
-- Pergunta: como o MRR evoluiu, sem o ruído de mês a mês?
-- Por que importa: MRR é o número principal de uma SaaS; a média móvel
-- separa tendência de oscilação pontual.
-- Técnica: date_trunc, média móvel de 3 meses com AVG OVER (ROWS).
-- Definição: MRR é a soma das faturas do mês (uma por cliente ativo).
WITH mensal AS (
    SELECT
        date_trunc('month', invoice_date)::date AS mes,
        SUM(amount)                             AS mrr,
        COUNT(*)                                AS clientes
    FROM invoices
    GROUP BY 1
)
SELECT
    to_char(mes, 'YYYY-MM')                                                    AS mes,
    mrr,
    clientes,
    ROUND(AVG(mrr) OVER (ORDER BY mes ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)) AS media_movel_3m,
    ROUND(mrr / clientes, 2)                                                   AS arpa
FROM mensal
ORDER BY mes DESC;
```

| mes | mrr | clientes | media_movel_3m | arpa |
| --- | --- | --- | --- | --- |
| 2026-11 | 928.579,00 | 390 | 899.298 | 2.380,97 |
| 2026-10 | 897.118,00 | 377 | 865.856 | 2.379,62 |
| 2026-09 | 872.197,00 | 366 | 829.807 | 2.383,05 |
| 2026-08 | 828.253,50 | 349 | 790.803 | 2.373,22 |
| 2026-07 | 788.969,50 | 336 | 759.252 | 2.348,12 |
| 2026-06 | 755.184,50 | 321 | 731.981 | 2.352,60 |
| 2026-05 | 733.602,00 | 310 | 708.319 | 2.366,46 |
| 2026-04 | 707.157,00 | 296 | 688.606 | 2.389,04 |
| 2026-03 | 684.197,00 | 285 | 676.573 | 2.400,69 |
| 2026-02 | 674.463,50 | 279 | 659.370 | 2.417,43 |
| 2026-01 | 671.057,00 | 277 | 634.269 | 2.422,59 |
| 2025-12 | 632.588,50 | 266 | 604.769 | 2.378,15 |
| 2025-11 | 599.162,50 | 258 | 581.266 | 2.322,34 |
| 2025-10 | 582.556,00 | 251 | 564.213 | 2.320,94 |
| 2025-09 | 562.079,50 | 245 | 547.691 | 2.294,20 |

30 linhas a mais.

## 11. Quanto o MRR cresce de um mês para o outro e de um ano para o outro?

[`11_crescimento_mom_yoy.sql`](consultas/11_crescimento_mom_yoy.sql)

```sql
-- Pergunta: quanto o MRR cresce de um mês para o outro e de um ano para o outro?
-- Por que importa: o mês a mês reage rápido; o ano a ano elimina a
-- sazonalidade. Os dois juntos dizem se a empresa está acelerando.
-- Técnica: LAG com deslocamento 1 e 12 sobre uma janela nomeada (WINDOW).
WITH mensal AS (
    SELECT date_trunc('month', invoice_date)::date AS mes, SUM(amount) AS mrr
    FROM invoices
    GROUP BY 1
)
SELECT
    to_char(mes, 'YYYY-MM')                              AS mes,
    mrr,
    ROUND(100 * (mrr / LAG(mrr) OVER w - 1), 1)          AS mom_pct,
    ROUND(100 * (mrr / LAG(mrr, 12) OVER w - 1), 1)      AS yoy_pct
FROM mensal
WINDOW w AS (ORDER BY mes)
ORDER BY mes DESC;
```

| mes | mrr | mom_pct | yoy_pct |
| --- | --- | --- | --- |
| 2026-11 | 928.579,00 | 3,5 | 55,0 |
| 2026-10 | 897.118,00 | 2,9 | 54,0 |
| 2026-09 | 872.197,00 | 5,3 | 55,2 |
| 2026-08 | 828.253,50 | 5,0 | 51,1 |
| 2026-07 | 788.969,50 | 4,5 | 48,0 |
| 2026-06 | 755.184,50 | 2,9 | 51,0 |
| 2026-05 | 733.602,00 | 3,7 | 54,9 |
| 2026-04 | 707.157,00 | 3,4 | 59,5 |
| 2026-03 | 684.197,00 | 1,4 | 56,3 |
| 2026-02 | 674.463,50 | 0,5 | 57,1 |
| 2026-01 | 671.057,00 | 6,1 | 60,4 |
| 2025-12 | 632.588,50 | 5,6 | 57,8 |
| 2025-11 | 599.162,50 | 2,9 | 71,8 |
| 2025-10 | 582.556,00 | 3,6 | 73,7 |
| 2025-09 | 562.079,50 | 2,6 | 82,2 |

30 linhas a mais.

## 12. De onde vem o crescimento do MRR em cada mês: clientes novos, expansão ou perda?

[`12_movimentos_de_mrr.sql`](consultas/12_movimentos_de_mrr.sql)

```sql
-- Pergunta: de onde vem o crescimento do MRR em cada mês: clientes novos, expansão ou perda?
-- Por que importa: dois meses com o mesmo crescimento podem ser saudáveis
-- (muita venda nova) ou frágeis (venda alta tapando churn alto).
-- Técnica: UNION ALL de entradas e saídas, FILTER, soma acumulada.
-- Definições: novo = assinaturas da primeira venda; expansão = de vendas a
-- quem já é cliente; perdido = MRR das assinaturas canceladas no mês.
WITH movimentos AS (
    SELECT
        date_trunc('month', s.start_date)::date                     AS mes,
        COALESCE(SUM(s.mrr) FILTER (WHERE o.type = 'novo_negocio'), 0) AS novo,
        COALESCE(SUM(s.mrr) FILTER (WHERE o.type = 'expansao'), 0)     AS expansao,
        0                                                              AS perdido
    FROM subscriptions AS s
    JOIN opportunities AS o USING (opportunity_id)
    GROUP BY 1
    UNION ALL
    SELECT date_trunc('month', end_date)::date, 0, 0, SUM(mrr)
    FROM subscriptions
    WHERE end_date IS NOT NULL
    GROUP BY 1
),
por_mes AS (
    SELECT mes, SUM(novo) AS novo, SUM(expansao) AS expansao, SUM(perdido) AS perdido
    FROM movimentos
    GROUP BY mes
)
SELECT
    to_char(mes, 'YYYY-MM')                                      AS mes,
    novo,
    expansao,
    -perdido                                                     AS perdido,
    novo + expansao - perdido                                    AS mrr_novo_liquido,
    SUM(novo + expansao - perdido) OVER (ORDER BY mes)           AS mrr_acumulado,
    ROUND(100 * perdido / NULLIF(novo + expansao, 0), 1)         AS perdido_sobre_ganho_pct
FROM por_mes
ORDER BY mes DESC;
```

| mes | novo | expansao | perdido | mrr_novo_liquido | mrr_acumulado | perdido_sobre_ganho_pct |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-11 | 36.280,00 | 2.768,00 | -9.214,00 | 29.834,00 | 929.329,00 | 23,6 |
| 2026-10 | 28.215,50 | 3.067,00 | -5.135,00 | 26.147,50 | 899.495,00 | 16,4 |
| 2026-09 | 54.561,50 | 2.283,00 | -16.263,00 | 40.581,50 | 873.347,50 | 28,6 |
| 2026-08 | 56.208,00 | 7.823,50 | -21.545,00 | 42.486,50 | 832.766,00 | 33,6 |
| 2026-07 | 43.431,50 | 1.667,00 | -10.693,50 | 34.405,00 | 790.279,50 | 23,7 |
| 2026-06 | 25.806,50 | 1.930,00 | -5.959,00 | 21.777,50 | 755.874,50 | 21,5 |
| 2026-05 | 33.623,50 | 3.192,00 | -10.893,00 | 25.922,50 | 734.097,00 | 29,6 |
| 2026-04 | 34.767,50 | 2.597,50 | -13.387,50 | 23.977,50 | 708.174,50 | 35,8 |
| 2026-03 | 23.132,00 | 0 | -14.505,50 | 8.626,50 | 684.197,00 | 62,7 |
| 2026-02 | 18.565,00 | 3.752,50 | -19.584,00 | 2.733,50 | 675.570,50 | 87,8 |
| 2026-01 | 42.118,50 | 5.493,50 | -8.548,50 | 39.063,50 | 672.837,00 | 18,0 |
| 2025-12 | 37.975,50 | 3.546,50 | -8.313,50 | 33.208,50 | 633.773,50 | 20,0 |
| 2025-11 | 21.384,00 | 1.402,50 | -6.766,50 | 16.020,00 | 600.565,00 | 29,7 |
| 2025-10 | 26.751,50 | 4.614,50 | -10.177,00 | 21.189,00 | 584.545,00 | 32,4 |
| 2025-09 | 25.201,00 | 6.881,00 | -19.199,50 | 12.882,50 | 563.356,00 | 59,8 |

30 linhas a mais.

## 13. Quanto a empresa já faturou no ano, comparado ao mesmo ponto do ano passado?

[`13_receita_acumulada_no_ano.sql`](consultas/13_receita_acumulada_no_ano.sql)

```sql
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
```

| mes | receita | acumulado_ano | acumulado_ano_anterior | vs_ano_anterior_pct |
| --- | --- | --- | --- | --- |
| 2026-01 | 671.057,00 | 671.057,00 | 418.448,50 | 60,4 |
| 2026-02 | 674.463,50 | 1.345.520,50 | 847.679,00 | 58,7 |
| 2026-03 | 684.197,00 | 2.029.717,50 | 1.285.369,50 | 57,9 |
| 2026-04 | 707.157,00 | 2.736.874,50 | 1.728.668,50 | 58,3 |
| 2026-05 | 733.602,00 | 3.470.476,50 | 2.202.155,50 | 57,6 |
| 2026-06 | 755.184,50 | 4.225.661,00 | 2.702.230,50 | 56,4 |
| 2026-07 | 788.969,50 | 5.014.630,50 | 3.235.220,50 | 55,0 |
| 2026-08 | 828.253,50 | 5.842.884,00 | 3.783.224,00 | 54,4 |
| 2026-09 | 872.197,00 | 6.715.081,00 | 4.345.303,50 | 54,5 |
| 2026-10 | 897.118,00 | 7.612.199,00 | 4.927.859,50 | 54,5 |
| 2026-11 | 928.579,00 | 8.540.778,00 | 5.527.022,00 | 54,5 |

## 14. Quais produtos sustentam o MRR atual?

[`14_mix_de_produtos_no_mrr.sql`](consultas/14_mix_de_produtos_no_mrr.sql)

```sql
-- Pergunta: quais produtos sustentam o MRR atual?
-- Por que importa: mostra a dependência de poucos produtos (curva de Pareto)
-- e onde vale investir em cross-sell.
-- Técnica: agregação dentro de função de janela (SUM(SUM(...)) OVER),
-- participação e participação acumulada.
SELECT
    p.name                                                            AS produto,
    p.category                                                        AS categoria,
    COUNT(*)                                                          AS assinaturas_ativas,
    SUM(s.mrr)                                                        AS mrr,
    ROUND(100 * SUM(s.mrr) / SUM(SUM(s.mrr)) OVER (), 1)              AS participacao_pct,
    ROUND(100 * SUM(SUM(s.mrr)) OVER (ORDER BY SUM(s.mrr) DESC)
              / SUM(SUM(s.mrr)) OVER (), 1)                           AS acumulado_pct
FROM subscriptions AS s
JOIN products AS p USING (product_id)
WHERE s.status = 'ativa'
GROUP BY p.product_id, p.name, p.category
ORDER BY mrr DESC;
```

| produto | categoria | assinaturas_ativas | mrr | participacao_pct | acumulado_pct |
| --- | --- | --- | --- | --- | --- |
| NovaCRM Enterprise | plataforma | 80 | 301.275,00 | 32,4 | 32,4 |
| NovaCRM Pro | plataforma | 195 | 240.714,00 | 25,9 | 58,3 |
| Assistente IA | add-on | 94 | 80.322,50 | 8,6 | 67,0 |
| Analytics | add-on | 117 | 77.728,50 | 8,4 | 75,3 |
| Automação de Marketing | add-on | 93 | 66.262,50 | 7,1 | 82,5 |
| Suporte Premium | serviço | 119 | 62.755,00 | 6,8 | 89,2 |
| NovaCRM Starter | plataforma | 115 | 53.777,50 | 5,8 | 95,0 |
| API e Integrações | add-on | 115 | 46.494,00 | 5,0 | 100,0 |

## 15. De cada turma de clientes, quantos continuam pagando depois de 3, 6, 12 e 24 meses?

[`15_coorte_de_retencao.sql`](consultas/15_coorte_de_retencao.sql)

```sql
-- Pergunta: de cada turma de clientes, quantos continuam pagando depois de 3, 6, 12 e 24 meses?
-- Por que importa: a coorte mostra se clientes novos ficam mais ou menos
-- tempo que os antigos, coisa que o churn médio esconde.
-- Técnica: coorte por trimestre da primeira fatura, age() para meses de vida,
-- COUNT(DISTINCT) com FILTER. Coorte que ainda não chegou ao mês fica vazia,
-- em vez de aparecer como 0%.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
primeira AS (
    SELECT account_id, MIN(invoice_date) AS inicio
    FROM invoices
    GROUP BY account_id
),
vida AS (
    SELECT
        p.account_id,
        date_trunc('quarter', p.inicio)::date AS coorte,
        (extract(year FROM age(i.invoice_date, p.inicio)) * 12
         + extract(month FROM age(i.invoice_date, p.inicio)))::int AS mes_de_vida
    FROM primeira AS p
    JOIN invoices AS i USING (account_id)
),
retencao AS (
    SELECT
        coorte,
        COUNT(DISTINCT account_id)                                        AS clientes,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 3)         AS m3,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 6)         AS m6,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 12)        AS m12,
        COUNT(DISTINCT account_id) FILTER (WHERE mes_de_vida = 24)        AS m24
    FROM vida
    GROUP BY coorte
)
SELECT
    to_char(r.coorte, 'YYYY') || ' T' || extract(quarter FROM r.coorte) AS coorte,
    r.clientes,
    CASE WHEN r.coorte + INTERVAL '6 months'  <= c.dia THEN ROUND(100.0 * r.m3  / r.clientes, 1) END AS mes_3_pct,
    CASE WHEN r.coorte + INTERVAL '9 months'  <= c.dia THEN ROUND(100.0 * r.m6  / r.clientes, 1) END AS mes_6_pct,
    CASE WHEN r.coorte + INTERVAL '15 months' <= c.dia THEN ROUND(100.0 * r.m12 / r.clientes, 1) END AS mes_12_pct,
    CASE WHEN r.coorte + INTERVAL '27 months' <= c.dia THEN ROUND(100.0 * r.m24 / r.clientes, 1) END AS mes_24_pct
FROM retencao AS r
CROSS JOIN corte AS c
ORDER BY r.coorte;
```

| coorte | clientes | mes_3_pct | mes_6_pct | mes_12_pct | mes_24_pct |
| --- | --- | --- | --- | --- | --- |
| 2023 T1 | 9 | 77,8 | 77,8 | 66,7 | 66,7 |
| 2023 T2 | 26 | 88,5 | 88,5 | 88,5 | 53,8 |
| 2023 T3 | 29 | 93,1 | 79,3 | 69,0 | 58,6 |
| 2023 T4 | 26 | 80,8 | 73,1 | 69,2 | 46,2 |
| 2024 T1 | 22 | 95,5 | 81,8 | 59,1 | 45,5 |
| 2024 T2 | 28 | 85,7 | 67,9 | 64,3 | 60,7 |
| 2024 T3 | 37 | 89,2 | 81,1 | 73,0 | 62,2 |
| 2024 T4 | 51 | 84,3 | 78,4 | 66,7 | sem dado |
| 2025 T1 | 32 | 84,4 | 84,4 | 81,3 | sem dado |
| 2025 T2 | 43 | 95,3 | 83,7 | 72,1 | sem dado |
| 2025 T3 | 39 | 92,3 | 89,7 | 87,2 | sem dado |
| 2025 T4 | 39 | 89,7 | 82,1 | sem dado | sem dado |
| 2026 T1 | 35 | 82,9 | 77,1 | sem dado | sem dado |
| 2026 T2 | 47 | 85,1 | sem dado | sem dado | sem dado |
| 2026 T3 | 68 | sem dado | sem dado | sem dado | sem dado |

1 linhas a mais.

## 16. Que fração dos clientes cancela a cada mês, e a taxa está subindo?

[`16_churn_mensal.sql`](consultas/16_churn_mensal.sql)

```sql
-- Pergunta: que fração dos clientes cancela a cada mês, e a taxa está subindo?
-- Por que importa: churn de 2% ao mês parece pouco, mas é perder um quarto
-- da base em um ano.
-- Técnica: base do mês anterior com LAG, LEFT JOIN para meses sem
-- cancelamento, média móvel de 3 meses.
-- Definição: cancelaram no mês ÷ clientes faturados no mês anterior.
WITH ativos AS (
    SELECT date_trunc('month', invoice_date)::date AS mes, COUNT(*) AS clientes
    FROM invoices
    GROUP BY 1
),
cancelados AS (
    SELECT date_trunc('month', end_date)::date AS mes, COUNT(DISTINCT account_id) AS cancelaram
    FROM subscriptions
    WHERE end_date IS NOT NULL
    GROUP BY 1
),
taxa AS (
    SELECT
        a.mes,
        LAG(a.clientes) OVER (ORDER BY a.mes)                                  AS base,
        COALESCE(c.cancelaram, 0)                                              AS cancelaram,
        1.0 * COALESCE(c.cancelaram, 0) / LAG(a.clientes) OVER (ORDER BY a.mes) AS churn
    FROM ativos AS a
    LEFT JOIN cancelados AS c USING (mes)
)
SELECT
    to_char(mes, 'YYYY-MM')                                                     AS mes,
    base                                                                        AS clientes_no_inicio,
    cancelaram,
    ROUND(100 * churn, 2)                                                       AS churn_pct,
    ROUND(100 * AVG(churn) OVER (ORDER BY mes ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS media_movel_3m_pct
FROM taxa
WHERE base IS NOT NULL
ORDER BY mes DESC;
```

| mes | clientes_no_inicio | cancelaram | churn_pct | media_movel_3m_pct |
| --- | --- | --- | --- | --- |
| 2026-11 | 377 | 4 | 1,06 | 1,30 |
| 2026-10 | 366 | 3 | 0,82 | 1,83 |
| 2026-09 | 349 | 7 | 2,01 | 2,29 |
| 2026-08 | 336 | 9 | 2,68 | 1,83 |
| 2026-07 | 321 | 7 | 2,18 | 1,51 |
| 2026-06 | 310 | 2 | 0,65 | 1,25 |
| 2026-05 | 296 | 5 | 1,69 | 1,63 |
| 2026-04 | 285 | 4 | 1,40 | 1,79 |
| 2026-03 | 279 | 5 | 1,79 | 1,95 |
| 2026-02 | 277 | 6 | 2,17 | 2,25 |
| 2026-01 | 266 | 5 | 1,88 | 2,19 |
| 2025-12 | 258 | 7 | 2,71 | 2,38 |
| 2025-11 | 251 | 5 | 1,99 | 2,60 |
| 2025-10 | 245 | 6 | 2,45 | 2,22 |
| 2025-09 | 239 | 8 | 3,35 | 2,01 |

29 linhas a mais.

## 17. Quanto vale, em receita, um cliente de cada plano ao longo da vida?

[`17_ltv_por_plano.sql`](consultas/17_ltv_por_plano.sql)

```sql
-- Pergunta: quanto vale, em receita, um cliente de cada plano ao longo da vida?
-- Por que importa: o LTV diz quanto dá para gastar para conquistar cada tipo
-- de cliente.
-- Técnica: DISTINCT ON para o plano da primeira venda, CTEs independentes
-- juntadas no fim.
-- Definição: LTV de receita = ARPA mensal ÷ churn mensal. Não desconta
-- custo de servir, que este banco não tem; é um teto, não o lucro.
WITH plano AS (
    SELECT DISTINCT ON (s.account_id) s.account_id, p.name AS plano
    FROM subscriptions AS s
    JOIN products AS p USING (product_id)
    WHERE p.category = 'plataforma'
    ORDER BY s.account_id, s.start_date
),
faturamento AS (
    SELECT pl.plano, COUNT(DISTINCT i.account_id) AS clientes, COUNT(*) AS clientes_mes, AVG(i.amount) AS arpa
    FROM invoices AS i
    JOIN plano AS pl USING (account_id)
    GROUP BY pl.plano
),
cancelados AS (
    SELECT pl.plano, COUNT(DISTINCT s.account_id) AS cancelaram
    FROM subscriptions AS s
    JOIN plano AS pl USING (account_id)
    WHERE s.status = 'cancelada'
    GROUP BY pl.plano
)
SELECT
    f.plano,
    f.clientes,
    ROUND(f.arpa, 2)                                       AS arpa_mensal,
    c.cancelaram,
    ROUND(100.0 * c.cancelaram / f.clientes_mes, 2)        AS churn_mensal_pct,
    ROUND(1.0 * f.clientes_mes / c.cancelaram, 1)          AS vida_media_meses,
    ROUND(f.arpa * f.clientes_mes / c.cancelaram)          AS ltv
FROM faturamento AS f
JOIN cancelados AS c USING (plano)
ORDER BY ltv DESC;
```

| plano | clientes | arpa_mensal | cancelaram | churn_mensal_pct | vida_media_meses | ltv |
| --- | --- | --- | --- | --- | --- | --- |
| NovaCRM Enterprise | 122 | 4.961,67 | 42 | 2,25 | 44,5 | 220.794 |
| NovaCRM Pro | 273 | 1.833,41 | 78 | 2,10 | 47,6 | 87.275 |
| NovaCRM Starter | 167 | 1.174,67 | 52 | 1,99 | 50,3 | 59.117 |

## 18. Quais clientes ativos o time de sucesso do cliente deve ligar esta semana?

[`18_clientes_em_risco.sql`](consultas/18_clientes_em_risco.sql)

```sql
-- Pergunta: quais clientes ativos o time de sucesso do cliente deve ligar esta semana?
-- Por que importa: churn evitado vale mais que venda nova, e a lista precisa
-- estar pronta na segunda-feira.
-- Técnica: LEFT JOIN LATERAL para buscar os sinais recentes de cada cliente,
-- pontuação com CASE.
-- Regra: pesos escolhidos à mão a partir da consulta 25 e do glossário de
-- sinais do projeto 01. O projeto 15 troca esta regra por um modelo.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
ativos AS (
    SELECT account_id, SUM(mrr) AS mrr
    FROM subscriptions
    WHERE status = 'ativa'
    GROUP BY account_id
),
sinais AS (
    SELECT a.account_id, a.mrr, t.tickets_90d, i.atrasos_6m, r.ultima_nota, t.csat_medio
    FROM ativos AS a
    CROSS JOIN corte AS c
    LEFT JOIN LATERAL (
        SELECT
            COUNT(*) FILTER (WHERE opened_at >= c.dia - INTERVAL '90 days') AS tickets_90d,
            AVG(csat)                                                       AS csat_medio
        FROM tickets
        WHERE account_id = a.account_id
    ) AS t ON TRUE
    LEFT JOIN LATERAL (
        SELECT COUNT(*) AS atrasos_6m
        FROM invoices
        WHERE account_id = a.account_id
          AND status = 'paga_com_atraso'
          AND invoice_date >= c.dia - INTERVAL '6 months'
    ) AS i ON TRUE
    LEFT JOIN LATERAL (
        SELECT rating AS ultima_nota
        FROM reviews
        WHERE account_id = a.account_id
        ORDER BY review_date DESC
        LIMIT 1
    ) AS r ON TRUE
)
SELECT
    acc.name                                                    AS cliente,
    acc.company_size                                            AS porte,
    s.mrr,
    s.tickets_90d,
    s.atrasos_6m,
    s.ultima_nota,
    ROUND(s.csat_medio, 1)                                      AS csat_medio,
    2 * s.tickets_90d
      + 3 * s.atrasos_6m
      + CASE WHEN s.ultima_nota <= 2 THEN 3 ELSE 0 END
      + CASE WHEN s.csat_medio < 3 THEN 2 ELSE 0 END            AS pontos_de_risco
FROM sinais AS s
JOIN accounts AS acc USING (account_id)
ORDER BY pontos_de_risco DESC, s.mrr DESC
LIMIT 15;
```

| cliente | porte | mrr | tickets_90d | atrasos_6m | ultima_nota | csat_medio | pontos_de_risco |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Silveira Fogaça e Filhos | 11-50 | 1.161,00 | 3 | 3 | sem dado | 2,0 | 17 |
| Peixoto Ltda. | 11-50 | 1.809,00 | 4 | 1 | 2 | 2,7 | 16 |
| Siqueira | 51-200 | 1.765,50 | 4 | 0 | 1 | 2,7 | 13 |
| Rocha | 11-50 | 1.078,50 | 3 | 2 | 4 | 3,3 | 12 |
| da Luz | 201-1000 | 5.503,00 | 4 | 0 | 2 | 4,0 | 11 |
| Garcia Fernandes - EI | 201-1000 | 4.395,00 | 3 | 1 | sem dado | 2,4 | 11 |
| Correia | 1-10 | 1.145,50 | 1 | 2 | 2 | 3,7 | 11 |
| Câmara Aparecida - ME | 201-1000 | 6.339,00 | 2 | 2 | 3 | 3,6 | 10 |
| Nascimento Montenegro - ME | 1000+ | 4.367,50 | 2 | 2 | 3 | 3,0 | 10 |
| da Cruz e Filhos | 11-50 | 1.782,00 | 2 | 2 | sem dado | 4,0 | 10 |
| Costela Nunes S/A | 201-1000 | 1.290,00 | 5 | 0 | sem dado | 4,0 | 10 |
| Ferreira | 51-200 | 1.096,50 | 1 | 2 | 3 | 2,8 | 10 |
| Machado Ltda. | 11-50 | 441,00 | 1 | 1 | 2 | 2,6 | 10 |
| Fogaça | 201-1000 | 4.032,50 | 2 | 1 | 3 | 2,5 | 9 |
| Marques Mendes - ME | 51-200 | 2.952,00 | 2 | 1 | sem dado | 2,0 | 9 |

## 19. Empresas pequenas cancelam mais que as grandes?

[`19_retencao_por_porte.sql`](consultas/19_retencao_por_porte.sql)

```sql
-- Pergunta: empresas pequenas cancelam mais que as grandes?
-- Por que importa: define para qual porte vale montar um time de sucesso do cliente.
-- Técnica: PERCENTILE_CONT com FILTER, ordem de categoria com array_position.
-- Definição: churn mensal = cancelaram ÷ clientes-mês faturados no período.
WITH vida AS (
    SELECT account_id, COUNT(*) AS meses
    FROM invoices
    GROUP BY account_id
),
cancelados AS (
    SELECT DISTINCT account_id
    FROM subscriptions
    WHERE status = 'cancelada'
)
SELECT
    a.company_size                                                       AS porte,
    COUNT(*)                                                             AS clientes,
    COUNT(c.account_id)                                                  AS cancelaram,
    ROUND(100.0 * COUNT(c.account_id) / COUNT(*), 1)                     AS cancelaram_pct,
    ROUND(100.0 * COUNT(c.account_id) / SUM(v.meses), 2)                 AS churn_mensal_pct,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY v.meses)
        FILTER (WHERE c.account_id IS NOT NULL)                          AS mediana_meses_ate_cancelar
FROM vida AS v
JOIN accounts AS a USING (account_id)
LEFT JOIN cancelados AS c USING (account_id)
GROUP BY a.company_size
ORDER BY array_position(ARRAY['1-10', '11-50', '51-200', '201-1000', '1000+'], a.company_size);
```

| porte | clientes | cancelaram | cancelaram_pct | churn_mensal_pct | mediana_meses_ate_cancelar |
| --- | --- | --- | --- | --- | --- |
| 1-10 | 80 | 24 | 30,0 | 1,68 | 9,5 |
| 11-50 | 160 | 51 | 31,9 | 2,35 | 5 |
| 51-200 | 176 | 52 | 29,5 | 2,15 | 9,5 |
| 201-1000 | 116 | 30 | 25,9 | 1,71 | 6 |
| 1000+ | 30 | 15 | 50,0 | 3,50 | 2 |

## 20. Quantos clientes compram de novo, e quanto tempo depois da primeira venda?

[`20_expansao_da_base.sql`](consultas/20_expansao_da_base.sql)

```sql
-- Pergunta: quantos clientes compram de novo, e quanto tempo depois da primeira venda?
-- Por que importa: expansão custa menos que venda nova; é a alavanca mais
-- barata de crescimento.
-- Técnica: LEFT JOIN entre primeira venda e primeira expansão,
-- GROUPING SETS para ver por safra e o total.
-- Cuidado: clientes antigos tiveram mais tempo para expandir; por isso a
-- quebra por ano da primeira venda.
WITH clientes AS (
    SELECT account_id, MIN(closed_date) AS primeira_venda
    FROM opportunities
    WHERE stage = 'Fechada Ganha' AND type = 'novo_negocio'
    GROUP BY account_id
),
expansoes AS (
    SELECT account_id, MIN(closed_date) AS primeira_expansao, SUM(amount) AS valor
    FROM opportunities
    WHERE stage = 'Fechada Ganha' AND type = 'expansao'
    GROUP BY account_id
)
SELECT
    COALESCE(extract(year FROM c.primeira_venda)::text, 'todos')                   AS ano_da_primeira_venda,
    COUNT(*)                                                                       AS clientes,
    COUNT(e.account_id)                                                            AS expandiram,
    ROUND(100.0 * COUNT(e.account_id) / COUNT(*), 1)                               AS expandiram_pct,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY e.primeira_expansao - c.primeira_venda) AS mediana_dias_ate_expandir,
    ROUND(SUM(e.valor))                                                            AS valor_anual_de_expansao
FROM clientes AS c
LEFT JOIN expansoes AS e USING (account_id)
GROUP BY GROUPING SETS ((extract(year FROM c.primeira_venda)), ())
ORDER BY ano_da_primeira_venda;
```

| ano_da_primeira_venda | clientes | expandiram | expandiram_pct | mediana_dias_ate_expandir | valor_anual_de_expansao |
| --- | --- | --- | --- | --- | --- |
| 2023 | 90 | 20 | 22,2 | 215,5 | 229.272 |
| 2024 | 138 | 39 | 28,3 | 246 | 505.668 |
| 2025 | 153 | 41 | 26,8 | 187 | 385.704 |
| 2026 | 181 | 14 | 7,7 | 161,5 | 110.652 |
| todos | 562 | 114 | 20,3 | 196,5 | 1.231.296 |

## 21. Quem tem o produto A costuma ter também o produto B?

[`21_cross_sell_pares.sql`](consultas/21_cross_sell_pares.sql)

```sql
-- Pergunta: quem tem o produto A costuma ter também o produto B?
-- Por que importa: dá ao vendedor o próximo produto a oferecer para cada conta.
-- Técnica: autojunção da cesta de produtos, suporte, confiança e lift
-- (análise de cesta de compras em SQL puro).
-- Definições: confiança = P(B | A). Lift = confiança ÷ P(B); acima de 1,
-- ter A aumenta a chance de ter B.
WITH cestas AS (
    SELECT DISTINCT o.account_id, p.name AS produto
    FROM opportunity_line_items AS li
    JOIN opportunities AS o USING (opportunity_id)
    JOIN products AS p ON p.product_id = li.product_id
    WHERE o.stage = 'Fechada Ganha'
),
total AS (
    SELECT COUNT(DISTINCT account_id) AS clientes FROM cestas
),
frequencia AS (
    SELECT produto, COUNT(*) AS clientes FROM cestas GROUP BY produto
),
pares AS (
    SELECT a.produto AS tem, b.produto AS tambem_tem, COUNT(*) AS clientes
    FROM cestas AS a
    JOIN cestas AS b ON b.account_id = a.account_id AND b.produto <> a.produto
    GROUP BY a.produto, b.produto
)
SELECT
    pr.tem,
    pr.tambem_tem,
    pr.clientes                                                        AS clientes_com_os_dois,
    ROUND(100.0 * pr.clientes / fa.clientes, 1)                        AS confianca_pct,
    ROUND(100.0 * fb.clientes / t.clientes, 1)                         AS base_pct,
    ROUND((1.0 * pr.clientes / fa.clientes) / (1.0 * fb.clientes / t.clientes), 2) AS lift
FROM pares AS pr
JOIN frequencia AS fa ON fa.produto = pr.tem
JOIN frequencia AS fb ON fb.produto = pr.tambem_tem
CROSS JOIN total AS t
WHERE pr.clientes >= 20  -- par raro dá lift alto por acaso
ORDER BY lift DESC, clientes_com_os_dois DESC
LIMIT 10;
```

| tem | tambem_tem | clientes_com_os_dois | confianca_pct | base_pct | lift |
| --- | --- | --- | --- | --- | --- |
| NovaCRM Enterprise | Suporte Premium | 101 | 82,8 | 29,5 | 2,80 |
| Suporte Premium | NovaCRM Enterprise | 101 | 60,8 | 21,7 | 2,80 |
| Assistente IA | Analytics | 79 | 61,7 | 27,8 | 2,22 |
| Analytics | Assistente IA | 79 | 50,6 | 22,8 | 2,22 |
| API e Integrações | Automação de Marketing | 69 | 44,8 | 21,9 | 2,05 |
| Automação de Marketing | API e Integrações | 69 | 56,1 | 27,4 | 2,05 |
| API e Integrações | NovaCRM Enterprise | 62 | 40,3 | 21,7 | 1,85 |
| NovaCRM Enterprise | API e Integrações | 62 | 50,8 | 27,4 | 1,85 |
| API e Integrações | Suporte Premium | 68 | 44,2 | 29,5 | 1,49 |
| Suporte Premium | API e Integrações | 68 | 41,0 | 27,4 | 1,49 |

## 22. Quanto custa conquistar um cliente em cada canal de marketing?

[`22_cac_por_canal.sql`](consultas/22_cac_por_canal.sql)

```sql
-- Pergunta: quanto custa conquistar um cliente em cada canal de marketing?
-- Por que importa: o CAC decide onde investir o próximo real de marketing.
-- Técnica: CTEs de custo, leads e clientes juntadas por canal, RANK.
-- Definições: cliente = lead que virou conta e pagou pelo menos uma fatura.
-- CAC aqui só conta mídia e eventos (custo das campanhas), não salário do
-- time de vendas, que este banco não tem.
WITH custo AS (
    SELECT channel, SUM(cost) AS investimento
    FROM campaigns
    GROUP BY channel
),
leads_por_canal AS (
    SELECT channel, COUNT(*) AS leads
    FROM leads
    GROUP BY channel
),
clientes AS (
    SELECT l.channel, COUNT(*) AS clientes
    FROM accounts AS a
    JOIN leads AS l ON l.lead_id = a.source_lead_id
    WHERE EXISTS (SELECT 1 FROM invoices AS i WHERE i.account_id = a.account_id)
    GROUP BY l.channel
)
SELECT
    RANK() OVER (ORDER BY c.investimento / cl.clientes)   AS posicao,
    c.channel                                             AS canal,
    ROUND(c.investimento)                                 AS investimento,
    lc.leads,
    cl.clientes,
    ROUND(c.investimento / lc.leads, 2)                   AS custo_por_lead,
    ROUND(100.0 * cl.clientes / lc.leads, 1)              AS lead_para_cliente_pct,
    ROUND(c.investimento / cl.clientes)                   AS cac
FROM custo AS c
JOIN leads_por_canal AS lc USING (channel)
JOIN clientes AS cl USING (channel)
ORDER BY posicao;
```

| posicao | canal | investimento | leads | clientes | custo_por_lead | lead_para_cliente_pct | cac |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | indicacao | 31.555 | 665 | 90 | 47,45 | 13,5 | 351 |
| 2 | email | 51.608 | 1.482 | 79 | 34,82 | 5,3 | 653 |
| 3 | organico | 62.152 | 932 | 58 | 66,69 | 6,2 | 1.072 |
| 4 | webinar | 119.530 | 948 | 67 | 126,09 | 7,1 | 1.784 |
| 5 | google_ads | 315.216 | 2.013 | 121 | 156,59 | 6,0 | 2.605 |
| 6 | linkedin_ads | 357.368 | 1.330 | 95 | 268,70 | 7,1 | 3.762 |
| 7 | evento | 578.297 | 630 | 52 | 917,93 | 8,3 | 11.121 |

## 23. Em quantos meses cada canal devolve o custo de conquistar o cliente?

[`23_payback_por_canal.sql`](consultas/23_payback_por_canal.sql)

```sql
-- Pergunta: em quantos meses cada canal devolve o custo de conquistar o cliente?
-- Por que importa: CAC baixo não basta; o canal precisa trazer cliente que
-- paga o suficiente e fica tempo suficiente.
-- Técnica: receita do primeiro ano por cliente com janela de datas,
-- CTE reaproveitando o CAC, razão receita ÷ CAC.
-- Definições: só entram clientes com 12 meses possíveis de faturamento até o
-- corte, para o primeiro ano estar completo. Payback = CAC ÷ receita média
-- mensal do primeiro ano (quem cancelou cedo puxa a média para baixo, como deve).
-- Limite: com os custos do gerador o payback sai irreal de tão curto (meses,
-- não anos), porque o CAC só tem mídia e eventos, sem o time de vendas. A
-- comparação ENTRE canais continua válida; o valor absoluto, não.
WITH corte AS (
    SELECT DATE '2026-11-30' AS dia
),
primeira AS (
    SELECT account_id, MIN(invoice_date) AS inicio
    FROM invoices
    GROUP BY account_id
),
primeiro_ano AS (
    SELECT p.account_id, SUM(i.amount) AS receita_12m
    FROM primeira AS p
    CROSS JOIN corte AS c
    JOIN invoices AS i
      ON i.account_id = p.account_id
     AND i.invoice_date < p.inicio + INTERVAL '12 months'
    WHERE p.inicio + INTERVAL '12 months' <= c.dia
    GROUP BY p.account_id
),
por_canal AS (
    SELECT l.channel, COUNT(*) AS clientes, AVG(pa.receita_12m) AS receita_12m
    FROM primeiro_ano AS pa
    JOIN accounts AS a USING (account_id)
    JOIN leads AS l ON l.lead_id = a.source_lead_id
    GROUP BY l.channel
),
-- mesmo CAC da consulta 22: investimento do canal ÷ clientes do canal
custo AS (
    SELECT channel, SUM(cost) AS investimento
    FROM campaigns
    GROUP BY channel
),
clientes AS (
    SELECT l.channel, COUNT(*) AS clientes
    FROM accounts AS a
    JOIN leads AS l ON l.lead_id = a.source_lead_id
    WHERE EXISTS (SELECT 1 FROM invoices AS i WHERE i.account_id = a.account_id)
    GROUP BY l.channel
),
cac AS (
    SELECT channel, investimento / clientes AS cac
    FROM custo
    JOIN clientes USING (channel)
)
SELECT
    pc.channel                                   AS canal,
    pc.clientes                                  AS clientes_com_12_meses,
    ROUND(c.cac)                                 AS cac,
    ROUND(pc.receita_12m)                        AS receita_primeiro_ano,
    ROUND(pc.receita_12m / c.cac, 1)             AS receita_sobre_cac,
    ROUND(c.cac / (pc.receita_12m / 12), 1)      AS payback_meses
FROM por_canal AS pc
JOIN cac AS c USING (channel)
ORDER BY payback_meses;
```

| canal | clientes_com_12_meses | cac | receita_primeiro_ano | receita_sobre_cac | payback_meses |
| --- | --- | --- | --- | --- | --- |
| indicacao | 60 | 351 | 21.487 | 61,3 | 0,2 |
| email | 51 | 653 | 20.342 | 31,1 | 0,4 |
| organico | 34 | 1.072 | 24.351 | 22,7 | 0,5 |
| webinar | 43 | 1.784 | 23.878 | 13,4 | 0,9 |
| google_ads | 79 | 2.605 | 20.518 | 7,9 | 1,5 |
| linkedin_ads | 63 | 3.762 | 26.987 | 7,2 | 1,7 |
| evento | 36 | 11.121 | 17.843 | 1,6 | 7,5 |

## 24. O suporte resolve mais rápido os tickets mais urgentes?

[`24_sla_de_suporte.sql`](consultas/24_sla_de_suporte.sql)

```sql
-- Pergunta: o suporte resolve mais rápido os tickets mais urgentes?
-- Por que importa: SLA por prioridade é contrato com o cliente; urgente
-- resolvido devagar vira cancelamento.
-- Técnica: diferença de TIMESTAMP em horas com extract(epoch), PERCENTILE_CONT,
-- média de booleano, ordem de categoria com array_position.
SELECT
    priority                                                              AS prioridade,
    COUNT(*)                                                              AS tickets,
    COUNT(*) FILTER (WHERE status = 'aberto')                             AS abertos,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (
        ORDER BY extract(epoch FROM closed_at - opened_at) / 3600)::numeric, 1) AS mediana_horas,
    ROUND(PERCENTILE_CONT(0.9) WITHIN GROUP (
        ORDER BY extract(epoch FROM closed_at - opened_at) / 3600)::numeric, 1) AS p90_horas,
    -- só os resolvidos entram: closed_at nulo vira NULL e AVG ignora
    ROUND(100.0 * AVG((closed_at - opened_at <= INTERVAL '24 hours')::int), 1) AS resolvidos_em_24h_pct
FROM tickets
GROUP BY priority
ORDER BY array_position(ARRAY['urgente', 'alta', 'média', 'baixa'], priority);
```

| prioridade | tickets | abertos | mediana_horas | p90_horas | resolvidos_em_24h_pct |
| --- | --- | --- | --- | --- | --- |
| urgente | 182 | 1 | 11,7 | 32,8 | 78,5 |
| alta | 454 | 0 | 10,3 | 31,3 | 84,1 |
| média | 831 | 2 | 9,3 | 28,7 | 86,4 |
| baixa | 666 | 1 | 8,9 | 25,9 | 88,9 |

## 25. Que tipo de ticket deixa o cliente mais insatisfeito, e a insatisfação antecede o cancelamento?

[`25_satisfacao_e_churn.sql`](consultas/25_satisfacao_e_churn.sql)

```sql
-- Pergunta: que tipo de ticket deixa o cliente mais insatisfeito, e a insatisfação antecede o cancelamento?
-- Por que importa: aponta o que corrigir no produto e confirma se CSAT
-- serve como alerta de churn.
-- Técnica: ROLLUP para o total, FILTER para comparar quem cancelou com quem
-- ficou na mesma linha.
WITH cancelados AS (
    SELECT DISTINCT account_id
    FROM subscriptions
    WHERE status = 'cancelada'
)
SELECT
    COALESCE(t.category, 'todas')                                              AS categoria,
    COUNT(*)                                                                   AS tickets,
    ROUND(100.0 * COUNT(t.csat) / NULLIF(COUNT(*) FILTER (WHERE t.status = 'resolvido'), 0), 1) AS responderam_pct,
    ROUND(AVG(t.csat), 2)                                                      AS csat_medio,
    ROUND(100.0 * AVG((t.csat <= 2)::int), 1)                                  AS insatisfeitos_pct,
    ROUND(AVG(t.csat) FILTER (WHERE c.account_id IS NULL), 2)                  AS csat_de_quem_ficou,
    ROUND(AVG(t.csat) FILTER (WHERE c.account_id IS NOT NULL), 2)              AS csat_de_quem_cancelou
FROM tickets AS t
LEFT JOIN cancelados AS c USING (account_id)
GROUP BY ROLLUP (t.category)
ORDER BY GROUPING(t.category), csat_medio;
```

| categoria | tickets | responderam_pct | csat_medio | insatisfeitos_pct | csat_de_quem_ficou | csat_de_quem_cancelou |
| --- | --- | --- | --- | --- | --- | --- |
| cobranca | 453 | 62,4 | 3,46 | 15,2 | 3,57 | 3,13 |
| erro | 409 | 63,3 | 3,46 | 16,2 | 3,56 | 3,18 |
| usabilidade | 435 | 59,5 | 3,51 | 13,9 | 3,62 | 3,24 |
| integracao | 410 | 57,3 | 3,52 | 15,7 | 3,66 | 3,14 |
| desempenho | 426 | 60,8 | 3,53 | 13,6 | 3,64 | 3,23 |
| todas | 2.133 | 60,7 | 3,49 | 14,9 | 3,61 | 3,19 |

## 26. Quanto da receita de 12 meses atrás a base de clientes ainda gera hoje?

[`26_nrr_e_grr.sql`](consultas/26_nrr_e_grr.sql)

```sql
-- Pergunta: quanto da receita de 12 meses atrás a base de clientes ainda gera hoje?
-- Por que importa: NRR é a métrica que investidor de SaaS olha primeiro.
-- Acima de 100%, a base cresce sozinha mesmo sem vender para ninguém novo.
-- Definições: para cada mês, pega os clientes faturados 12 meses antes.
-- NRR = MRR deles hoje ÷ MRR deles naquela época (expansão soma, churn zera).
-- GRR = o mesmo, mas cada cliente conta no máximo o que pagava: só mede perda.
-- Técnica: autojunção do MRR por cliente com deslocamento de 12 meses, LEAST.
WITH mensal AS (
    SELECT account_id, date_trunc('month', invoice_date)::date AS mes, SUM(amount) AS mrr
    FROM invoices
    GROUP BY 1, 2
),
pares AS (
    SELECT
        (a.mes + INTERVAL '12 months')::date AS mes,
        a.mrr                                AS mrr_inicio,
        COALESCE(b.mrr, 0)                   AS mrr_hoje  -- quem cancelou vira zero
    FROM mensal AS a
    LEFT JOIN mensal AS b
      ON b.account_id = a.account_id
     AND b.mes = (a.mes + INTERVAL '12 months')::date
)
SELECT
    to_char(mes, 'YYYY-MM')                                          AS mes,
    COUNT(*)                                                         AS clientes_12m_antes,
    SUM(mrr_inicio)                                                  AS mrr_12m_antes,
    SUM(mrr_hoje)                                                    AS mrr_hoje,
    ROUND(100 * SUM(mrr_hoje) / SUM(mrr_inicio), 1)                  AS nrr_pct,
    ROUND(100 * SUM(LEAST(mrr_hoje, mrr_inicio)) / SUM(mrr_inicio), 1) AS grr_pct
FROM pares
WHERE mes <= (SELECT MAX(mes) FROM mensal)
GROUP BY mes
ORDER BY mes DESC;
```

| mes | clientes_12m_antes | mrr_12m_antes | mrr_hoje | nrr_pct | grr_pct |
| --- | --- | --- | --- | --- | --- |
| 2026-11 | 258 | 599.162,50 | 534.375,00 | 89,2 | 84,8 |
| 2026-10 | 251 | 582.556,00 | 518.994,00 | 89,1 | 84,8 |
| 2026-09 | 245 | 562.079,50 | 504.851,00 | 89,8 | 84,8 |
| 2026-08 | 239 | 548.003,50 | 487.956,00 | 89,0 | 83,3 |
| 2026-07 | 231 | 532.990,00 | 475.362,50 | 89,2 | 83,4 |
| 2026-06 | 220 | 500.075,00 | 446.456,00 | 89,3 | 83,0 |
| 2026-05 | 211 | 473.487,00 | 426.800,50 | 90,1 | 83,4 |
| 2026-04 | 197 | 443.299,00 | 402.141,00 | 90,7 | 83,7 |
| 2026-03 | 191 | 437.690,50 | 392.282,00 | 89,6 | 82,6 |
| 2026-02 | 184 | 429.230,50 | 375.908,00 | 87,6 | 80,7 |
| 2026-01 | 182 | 418.448,50 | 365.004,00 | 87,2 | 80,0 |
| 2025-12 | 177 | 400.875,00 | 334.057,00 | 83,3 | 76,4 |
| 2025-11 | 162 | 348.765,50 | 297.026,00 | 85,2 | 78,0 |
| 2025-10 | 150 | 335.397,00 | 277.020,50 | 82,6 | 75,0 |
| 2025-09 | 139 | 308.459,00 | 254.292,00 | 82,4 | 75,2 |

18 linhas a mais.

## 27. Quanto do MRR depende dos maiores clientes?

[`27_concentracao_de_receita.sql`](consultas/27_concentracao_de_receita.sql)

```sql
-- Pergunta: quanto do MRR depende dos maiores clientes?
-- Por que importa: se 10% dos clientes fazem metade da receita, perder um
-- deles é um trimestre ruim. Define quem recebe atendimento dedicado.
-- Técnica: NTILE(10) para decis, participação e participação acumulada
-- com SUM(SUM()) OVER.
WITH atual AS (
    SELECT account_id, SUM(mrr) AS mrr
    FROM subscriptions
    WHERE status = 'ativa'
    GROUP BY account_id
),
decis AS (
    SELECT account_id, mrr, NTILE(10) OVER (ORDER BY mrr DESC, account_id) AS decil
    FROM atual
)
SELECT
    decil,
    COUNT(*)                                                              AS clientes,
    MIN(mrr)                                                              AS menor_mrr,
    MAX(mrr)                                                              AS maior_mrr,
    SUM(mrr)                                                              AS mrr,
    ROUND(100 * SUM(mrr) / SUM(SUM(mrr)) OVER (), 1)                      AS participacao_pct,
    ROUND(100 * SUM(SUM(mrr)) OVER (ORDER BY decil) / SUM(SUM(mrr)) OVER (), 1) AS acumulado_pct
FROM decis
GROUP BY decil
ORDER BY decil;
```

| decil | clientes | menor_mrr | maior_mrr | mrr | participacao_pct | acumulado_pct |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 39 | 4.870,00 | 7.179,00 | 224.093,50 | 24,1 | 24,1 |
| 2 | 39 | 3.862,00 | 4.870,00 | 172.320,00 | 18,5 | 42,7 |
| 3 | 39 | 2.833,50 | 3.821,00 | 126.212,00 | 13,6 | 56,2 |
| 4 | 39 | 2.239,00 | 2.766,50 | 97.527,00 | 10,5 | 66,7 |
| 5 | 39 | 1.851,00 | 2.235,00 | 79.109,50 | 8,5 | 75,2 |
| 6 | 39 | 1.585,00 | 1.851,00 | 67.322,00 | 7,2 | 82,5 |
| 7 | 39 | 1.290,00 | 1.526,50 | 52.312,00 | 5,6 | 88,1 |
| 8 | 39 | 1.161,00 | 1.290,00 | 48.226,50 | 5,2 | 93,3 |
| 9 | 39 | 889,00 | 1.161,00 | 42.127,00 | 4,5 | 97,8 |
| 10 | 39 | 416,50 | 885,50 | 20.079,50 | 2,2 | 100,0 |
