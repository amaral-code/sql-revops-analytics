# Runbook

## Recriar o banco

```bash
python carregar.py              # apaga e recria os esquemas novatech e bruto, carrega a seed 42
python responder.py --markdown  # regera RESPOSTAS.md
pytest                          # confere tudo
```

`carregar.py` **apaga** os esquemas antes de carregar: use um banco só para isto. No Supabase, conecte pelo *Session
pooler*, como diz o README. A conexão vem das variáveis `PG*`; as que estiverem no ambiente valem mais que as do `.env`.

## O CI falhou em "RESPOSTAS.md diverge"

Alguma resposta mudou. Rode `python responder.py --markdown` e veja o `git diff RESPOSTAS.md`:

- mudou porque uma consulta mudou de propósito: faça o commit do arquivo junto com a consulta;
- mudou sem ninguém mexer nas consultas: o gerador (01) ou o PostgreSQL mudou de versão. Não aceite o diff sem entender
  qual número mudou e por quê.

## Uma checagem de qualidade devolveu linhas

Cada arquivo em `qualidade/` devolve as linhas que violam a regra. Rode o arquivo sozinho para ver quais:

```bash
PGOPTIONS="-c search_path=novatech" psql -f qualidade/02_faturamento_sem_buracos.sql
```

Corrija na origem (o gerador, ou o sistema que alimenta o banco) e carregue de novo. Não mude a regra para passar; se a
regra estiver errada, mude com um teste que planta o erro que ela deve achar.

## Uma consulta ficou lenta

1. `EXPLAIN (ANALYZE, BUFFERS)` na consulta. Procure `Seq Scan` numa tabela grande dentro de um laço (`Nested Loop`).
2. Se a busca for por chave estrangeira, falta índice: o PostgreSQL não cria sozinho. Os 7 de hoje estão em
   `esquema/02_indices.sql`.
3. Se a consulta lê a tabela inteira para agregar, índice não ajuda. `python experimentos/escala.py 8000 80000` mostra
   como cada consulta cresce com o banco.

## Conferir se as consultas aguentam outro banco

`python experimentos/robustez_seeds.py 1 2 3` carrega cada seed do zero e roda as 27 consultas, as 8 checagens e a
limpeza. Um erro numa seed é um defeito que a seed 42 escondia.
