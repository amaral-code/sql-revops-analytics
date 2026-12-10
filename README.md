[English](README.en.md)

[![CI](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml/badge.svg)](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/ci.yml) [![Release](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/release.yml/badge.svg)](https://github.com/amaral-code/sql-revops-analytics/actions/workflows/release.yml) [![Versão](https://img.shields.io/github/v/release/amaral-code/sql-revops-analytics)](https://github.com/amaral-code/sql-revops-analytics/releases)

# SQL RevOps Analytics

27 perguntas de negócio de uma SaaS B2B respondidas em SQL, sobre os dados da NovaTech no PostgreSQL (Supabase). Cada consulta traz a pergunta, por que ela importa, a técnica usada e um teste que confere a resposta.

## Como explicar em 1 minuto

1. **Problema:** uma SaaS B2B tem 27 perguntas recorrentes (funil, MRR, churn, NRR, CAC, suporte) e cada área calculava do seu jeito.
2. **Decisão:** SQL puro no PostgreSQL, com o banco se defendendo (chaves e `CHECK`), regras entre tabelas em arquivos próprios e views como contrato com o painel. Alternativas e custo em [docs/decisoes.md](docs/decisoes.md).
3. **Engenharia:** CTE, funções de janela, coortes e percentis; 8 checagens provadas por erro plantado; limpeza medida contra gabarito; respostas conferidas contra pandas; CI regera as respostas num banco limpo.
4. **Prova:** 73 testes; as 27 consultas, as 8 checagens e a limpeza sem erro em 11 seeds; com 10 vezes mais dados, crescimento linear, a mais lenta em 1,1 s.
5. **O que deu errado:** a limpeza que acertava **100%** do gabarito acertou **0 de 7** casos de sujeira de formulário de verdade (tab e espaço não separável no e-mail, telefone fixo, setor em branco). A duplicata com tab no fim passava como lead novo.

## Onde ele entra

```mermaid
flowchart LR
    G["01 gerador"] --> S["09 este projeto<br/>PostgreSQL, 27 consultas"]
    S -->|"views vw_*"| T["10 painel no Tableau"]
    G --> W["07 warehouse dbt"]
    S -. "MRR contratado igual:<br/>R$ 929.329" .- W
```

## O que rodou e onde

| Peça | Ferramenta | Onde roda | Por quê |
| --- | --- | --- | --- |
| Banco | PostgreSQL 17 | Supabase (gratuito); Docker local e serviço do CI | restrições de verdade, de graça |
| Carga | psycopg 3, `COPY` | local | 37.747 linhas, mais 8.400 leads sujos |
| Consultas, checagens e limpeza | SQL | o banco | a regra mora num lugar só |
| Conferência | pytest e pandas | CI | 73 testes, 10 respostas recalculadas |
| Robustez e escala | `experimentos/` | local, Docker | 11 seeds; 8 mil e 80 mil leads |

## Em resumo

- **27 consultas** em cinco áreas: funil e vendas, receita, clientes, marketing e suporte.
- **Qualidade de dados em SQL:** 8 checagens que cruzam tabelas (a fatura bate com o contrato, o funil não pula etapa), cada uma provada por um erro plantado.
- **Limpeza de dados em SQL:** 8.400 leads sujos limpos por uma view, com precisão e recall medidos contra o gabarito.
- **Camada de views** pronta para o dashboard: uma linha por cliente, por oportunidade e por mês.
- **SQL de analista:** CTE, window functions (`LAG`, `LEAD`, `RANK`, `ROW_NUMBER`, `FIRST_VALUE`, médias móveis), `FILTER`, `GROUPING SETS`, `ROLLUP`, `LATERAL`, `NTILE`, percentis, coortes e `regexp_replace`.
- **Respostas conferidas:** 8 resultados do SQL são recalculados em pandas e comparados por teste; o CI regera as respostas num PostgreSQL limpo e falha se divergirem.
- **Banco que se defende:** 13 chaves primárias, 16 estrangeiras e 32 regras `CHECK`.
- **Todas as respostas** estão em [RESPOSTAS.md](RESPOSTAS.md), com o SQL e o resultado.

## Arquitetura

```mermaid
flowchart LR
    G["gerador novatech v1.1.0<br/>(projeto 01)"] -->|COPY| N[("esquema novatech<br/>13 tabelas<br/>PK, FK e CHECK")]
    G -->|COPY| B[("esquema bruto<br/>8.400 leads sujos<br/>e gabarito")]
    B --> L["view leads_limpos<br/>limpeza medida"]
    N --> C["27 consultas<br/>de negócio"]
    N --> Q["8 checagens<br/>de qualidade"]
    N --> V["views vw_clientes,<br/>vw_oportunidades,<br/>vw_mrr_mensal"]
    C --> R["RESPOSTAS.md"]
    V --> T["dashboard no Tableau<br/>(projeto 10)"]
```

O esquema `novatech` é a fonte confiável: só entra dado que passa pelas restrições. O `bruto` aceita qualquer texto, como um formulário de site, e a limpeza acontece numa view, medida contra o gabarito. As views são o contrato com quem consome os dados, como o dashboard.

## O que os dados mostram (seed 42)

| Área | Achado | Consulta |
| --- | --- | --- |
| Funil | 36,9% das oportunidades chegam a Fechada Ganha; a maior perda é de Proposta para Negociação, onde só 74,0% passam | [02](consultas/02_funil_por_etapa.sql) |
| Vendas | Ciclo mediano de 47 dias, p90 de 72 | [03](consultas/03_ciclo_de_venda.sql) |
| Vendas | Win rate vai de 22,5% a 51,3% entre vendedores; a média do time é 38,8% | [04](consultas/04_win_rate_por_vendedor.sql) |
| Pipeline | Cobertura de 1,62 (0,91 ponderada pela chance de ganhar), abaixo da regra de bolso de 3 | [08](consultas/08_cobertura_de_pipeline.sql) |
| Receita | MRR faturado de R$ 928.579 em nov 2026 (o contratado é R$ 929.329): +3,5% no mês e +55,0% em um ano | [11](consultas/11_crescimento_mom_yoy.sql) |
| Receita | Faturamento de 2026 até novembro: R$ 8,54 milhões, 54,5% acima do mesmo período de 2025 | [13](consultas/13_receita_acumulada_no_ano.sql) |
| Receita | Os planos Enterprise e Pro somam 58,3% do MRR | [14](consultas/14_mix_de_produtos_no_mrr.sql) |
| Retenção | NRR de 89,2% e GRR de 84,8%: a base de um ano atrás gera hoje 89,2% da receita de então, e o crescimento vem de clientes novos | [26](consultas/26_nrr_e_grr.sql) |
| Receita | Os 10% maiores clientes fazem 24,1% do MRR; os 30% maiores, 56,2% | [27](consultas/27_concentracao_de_receita.sql) |
| Clientes | Um cliente Enterprise vale R$ 220.794 em receita na vida; um Starter, R$ 59.117 | [17](consultas/17_ltv_por_plano.sql) |
| Clientes | 20,3% dos clientes compram de novo, em mediana 196,5 dias depois da primeira venda | [20](consultas/20_expansao_da_base.sql) |
| Cross-sell | 82,8% de quem tem Enterprise também tem Suporte Premium (lift 2,80) | [21](consultas/21_cross_sell_pares.sql) |
| Marketing | Indicação conquista cliente por R$ 351; evento, por R$ 11.121 (32 vezes mais) | [22](consultas/22_cac_por_canal.sql) |
| Suporte | Ticket urgente demora mais que o de baixa prioridade: mediana de 11,7 h contra 8,9 h | [24](consultas/24_sla_de_suporte.sql) |
| Suporte | CSAT de quem cancelou: 3,19; de quem ficou: 3,61 | [25](consultas/25_satisfacao_e_churn.sql) |

## As 27 perguntas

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
| [26](consultas/26_nrr_e_grr.sql) | Quanto da receita de 12 meses atrás a base ainda gera? | autojunção com deslocamento, `LEAST` |
| [27](consultas/27_concentracao_de_receita.sql) | Quanto do MRR depende dos maiores clientes? | `NTILE`, participação acumulada |

## Qualidade de dados

Restrições `CHECK` olham uma linha de cada vez. Regras que cruzam tabelas ficam em [`qualidade/`](qualidade): cada arquivo devolve as linhas que violam a regra, e o esperado é nenhuma.

| Checagem | Regra |
| --- | --- |
| [01](qualidade/01_valor_da_oportunidade_bate_com_itens.sql) | valor da oportunidade = soma dos itens × 12 |
| [02](qualidade/02_faturamento_sem_buracos.sql) | cliente ativo é faturado todo mês, sem pular |
| [03](qualidade/03_nada_depois_do_cancelamento.sql) | nenhuma fatura, ticket ou avaliação depois do cancelamento |
| [04](qualidade/04_conta_cancela_inteira.sql) | todas as assinaturas da conta terminam juntas |
| [05](qualidade/05_funil_em_ordem.sql) | a oportunidade não pula etapa nem volta no tempo |
| [06](qualidade/06_lead_e_conta_coerentes.sql) | lead convertido vira uma conta, na data da conversão |
| [07](qualidade/07_um_contato_principal_por_conta.sql) | exatamente um contato principal por conta |
| [08](qualidade/08_mrr_faturado_bate_com_assinaturas.sql) | cada fatura bate com as assinaturas vigentes |

As 8 dão zero violações na seed 42. Para provar que não estão só quebradas, o teste planta um erro para cada uma, dentro de uma transação desfeita no fim, e exige que ela o encontre.

## Limpeza de dados

O gerador do projeto 01 cria uma cópia suja dos leads e um gabarito de cada erro injetado. Os 8.400 leads sujos entram no esquema `bruto`, só com colunas de texto, e a view [`bruto.leads_limpos`](esquema/04_leads_limpos.sql) faz a limpeza:

- e-mail em minúsculas e sem espaços, que vira a chave de duplicidade;
- duplicata removida com `FIRST_VALUE` por e-mail, mantendo o registro original;
- telefone em cinco formatos convertido para `+55DDNNNNNNNNN` com `regexp_replace`;
- espaços sobrando removidos; e-mail fora do formato, empresa em caixa única e setor vazio sinalizados.

[`acerto_contra_gabarito.sql`](limpeza/acerto_contra_gabarito.sql) mede o resultado:

| Problema | No gabarito | Precisão | Recall |
| --- | --- | --- | --- |
| registro duplicado | 400 | 100% | 100% |
| telefone fora do padrão | 1.200 | 100% | 100% |
| espaços sobrando | 400 | 100% | 100% |
| e-mail inválido | 160 | 100% | 100% |
| maiúsculas trocadas | 480 | 100% | 100% |
| campo vazio | 320 | 100% | 100% |

A sujeira do gerador segue padrões conhecidos, por isso o acerto é total. **Contra sujeira que o gerador não faz, a primeira versão acertou 0 de 7** ([casos](tests/test_consultas.py), [resultado](resultados/sujeira_nova.csv)):

| Caso de formulário de verdade | Antes | Depois |
| --- | --- | --- |
| e-mail com tab, quebra de linha ou espaço não separável (U+00A0) | a duplicata passava como lead novo | reconhecida |
| telefone fixo, 8 dígitos depois do DDD | descartado | `+55DDNNNNNNNN` |
| empresa com U+00A0 repetido | os espaços ficavam | um espaço só |
| setor vazio ou só com espaços | não era marcado | marcado como faltando |

`btrim` só corta o espaço comum; agora as pontas são cortadas com `[\s\u00a0]`. O gabarito continua em 100%. Em dado real ainda haveria casos que ninguém lembrou: uma biblioteca de telefone conhece todos os formatos, a regex só os que alguém escreveu.

## Camada de views

[`05_views.sql`](esquema/05_views.sql) cria `vw_clientes` (uma linha por cliente pagante, com plano, canal, vendedor e MRR), `vw_oportunidades` (uma linha por oportunidade, com uma coluna por etapa alcançada, no formato de gráfico de funil) e `vw_mrr_mensal`. É o que o [dashboard do projeto 10](https://github.com/amaral-code/tableau-sales-funnel) lê, e os testes conferem que as três batem com as consultas.

## Como rodar

Os dados vêm do [gerador do projeto 01](https://github.com/amaral-code/novatech-data-generator), instalado na versão v1.1.0. A mesma seed gera o mesmo banco em qualquer máquina.

```bash
python -m venv .venv
.venv\Scripts\activate          # Linux e macOS: source .venv/bin/activate
pip install -r requirements.txt
copy .env.example .env          # preencha com os dados do seu PostgreSQL
python carregar.py              # cria os esquemas e carrega 37.747 linhas, mais 8.400 leads sujos
python responder.py             # roda as 27 consultas
python responder.py 08 18       # só algumas
python responder.py --markdown  # regera RESPOSTAS.md
pytest                          # 73 testes
python experimentos/robustez_seeds.py 1 2 3   # outras seeds
python experimentos/escala.py 8000 80000      # tempo com 10 vezes mais dados
```

Funciona com qualquer PostgreSQL 15 ou mais novo. No Supabase, use a conexão **Session pooler**. As tabelas ficam no esquema `novatech`, fora do `public`, e por isso não aparecem na API automática do Supabase.

## Qualidade

- **73 testes:** as 27 consultas rodam; 10 respostas são recalculadas em pandas e comparadas; as 8 checagens de qualidade passam e acham o erro plantado; a limpeza bate com o gabarito e com 7 casos de sujeira que o gerador não faz; as views batem com as consultas; o banco recusa oportunidade fechada sem data, nota fora de 1 a 5, contato sem conta e fatura duplicada.
- **CI:** cada push sobe um PostgreSQL 17 descartável, carrega a seed 42, roda os testes e regera o `RESPOSTAS.md`. Se o arquivo publicado divergir, o CI falha.
- **Duas contas que se confirmam:** o MRR somado pelos movimentos (consulta 12) e pelas assinaturas ativas (consulta 14) dá o mesmo R$ 929.329.

## Desempenho

O PostgreSQL indexa sozinho a chave primária, mas não a estrangeira. Com 7 índices nas chaves usadas em junção ([02_indices.sql](esquema/02_indices.sql)), medidos com `EXPLAIN ANALYZE` no Supabase (mediana de 7 execuções):

| Consulta | Sem índice | Com índice |
| --- | --- | --- |
| 18, clientes em risco (3 buscas `LATERAL` por cliente) | 59,7 ms | 4,0 ms (14,8 vezes) |
| 15, 21 e 23 (agregam a tabela inteira) | sem mudança | sem mudança |

Índice ajuda quando a consulta busca poucas linhas de cada vez; quando ela lê tudo para agregar, não muda nada.

## Falhas e achados

| O que aconteceu | Como apareceu | O que mudou |
| --- | --- | --- |
| Limpeza com 100% no gabarito e 0 de 7 em sujeira nova | 7 casos de formulário, 10/12 | espaço inclui tab, quebra de linha e U+00A0; telefone fixo; setor em branco |
| "MRR" com dois valores no mesmo README (R$ 928.579 e R$ 929.329) | revisão | os dois com nome: faturado e contratado. Diferença medida: no máximo 1,06%, nunca na direção do crescimento |
| Consultas vistas só na seed 42 e no tamanho de hoje | [robustez](experimentos/robustez_seeds.py) e [escala](experimentos/escala.py) | nenhum problema: 11 seeds sem erro; 10 vezes mais dados, tempo linear |
| A consulta 18 levava 59,7 ms | `EXPLAIN ANALYZE` | índices nas chaves estrangeiras: 4,0 ms |

## Limitações

- Os dados são sintéticos, e os padrões foram **programados** no gerador. As consultas demonstram método, não um achado sobre o mercado.
- **CAC e payback** só contam mídia e eventos, sem o custo do time de vendas, que o banco não tem. Por isso o payback sai em meses, e não em anos como numa SaaS real. A comparação entre canais continua válida; o valor absoluto, não.
- **Motivos de perda** (consulta 06) aparecem distribuídos por igual entre as etapas, porque o gerador sorteia o motivo ao acaso.
- **Porte 1000+** (consulta 19) tem só 30 clientes: o churn mais alto ali pode ser acaso.
- A data de corte é 30/11/2026, o fim do período gerado.
- **A view de limpeza no Supabase é a anterior ao conserto:** o banco publicado não foi recarregado.
- **Escala medida até 10 vezes**, num PostgreSQL em Docker local; o Supabase gratuito é menor.

## Tecnologias

SQL (PostgreSQL 17, Supabase), Python 3.11, psycopg 3, pandas, pytest, GitHub Actions.

## CI/CD

| Workflow | Quando | O que faz |
| --- | --- | --- |
| CI (`ci.yml`) | push e pull request | lint com ruff; testes contra um PostgreSQL 17 descartável e as respostas iguais às publicadas |
| Release (`release.yml`) | tag `v*` | roda os testes de novo, gera as consultas, o esquema e as respostas e publica a release sozinho |
| Dependabot | todo mês | pull request para atualizar actions e dependências; o CI decide se entra |

Nova versão: `git tag vX.Y.Z && git push origin vX.Y.Z`.

