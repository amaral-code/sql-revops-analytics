# Decisões

## O que foi decidido

| Decisão | Motivo |
| --- | --- |
| PostgreSQL (Supabase) com chaves e `CHECK` no esquema `novatech` | o banco recusa dado impossível antes de qualquer consulta: 13 chaves primárias, 16 estrangeiras, 32 regras |
| Camada `bruto` só de texto, limpa por uma view | a limpeza mora num lugar só e sempre reflete o dado de hoje |
| Regras que cruzam tabelas em `qualidade/`, uma por arquivo, devolvendo as linhas ruins | `CHECK` olha uma linha; "a fatura bate com o contrato" precisa de duas tabelas |
| Cada checagem provada com um erro plantado | uma checagem que nunca acha nada pode estar quebrada |
| Respostas conferidas contra pandas e `RESPOSTAS.md` regerado no CI | duas implementações que concordam; e uma resposta não muda sem alguém ver |
| Índice só nas chaves estrangeiras usadas em junção | o PostgreSQL não cria sozinho; medido com `EXPLAIN ANALYZE` |
| Views (`vw_*`) como contrato com o painel | o painel (projeto 10) não depende do formato das tabelas |
| Data de corte fixa em 30/11/2026 nas consultas que precisam de "hoje" | o resultado não muda com o dia em que se roda |

## Alternativas e custo

| Pergunta | Escolhido | Alternativas | O que custou a escolha |
| --- | --- | --- | --- |
| Onde guardar | PostgreSQL no Supabase, plano gratuito | BigQuery; Snowflake; DuckDB local | Linha a linha e com restrições de verdade. Não é colunar: com 10 vezes mais dados a consulta mais lenta foi a 1,1 s; com 1.000 vezes, pediria um banco analítico |
| Onde transformar | SQL puro, com views | dbt (projeto 07); pandas | Mostra o SQL na mão. Sem linhagem nem testes declarativos, que o 07 tem |
| Limpeza | view com `regexp_replace` | biblioteca Python (phonenumbers, email-validator); limpar na entrada | Fica no banco e é medida contra o gabarito. Uma biblioteca de telefone conhece todos os formatos; a regex só os que alguém lembrou (desvio 1) |
| MRR do mês | duas definições, com nome: faturado (10, 11, `vw_mrr_mensal`) e contratado (12, 14) | uma só | Faturado é o que entrou no caixa; contratado é o que vale no fim do mês. Diferença medida: no máximo 1,06% (mar/2024), e nunca discordam na direção do crescimento |
| Duplicidade de lead | e-mail normalizado | e-mail + telefone; similaridade de nome | Simples e exato no gerador. Em dado real, a mesma pessoa com dois e-mails passa |

## Desvios

1. **Limpeza boa só para a sujeira conhecida.** O acerto de 100% contra o gabarito media a sujeira que o gerador sabe
   fazer. Em 10/12/2026, 7 casos de formulário de verdade foram testados: tab, quebra de linha e espaço não separável
   (U+00A0) no e-mail e na empresa, telefone fixo, setor vazio e só com espaços. A limpeza acertou **0 de 7**: `btrim`
   só corta o espaço comum, a regra de telefone só conhecia celular, e setor `''` não era nulo. Depois do conserto,
   7 de 7, e o gabarito continua em 100%.
2. **Robustez e escala, que não deram problema.** As 27 consultas, as 8 checagens e a limpeza rodaram sem erro nas
   seeds 1 a 10, além da 42. Com 10 vezes mais leads, cada consulta ficou de 3,8 a 12,1 vezes mais lenta: crescimento
   linear, sem nenhuma explodir.
