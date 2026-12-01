"""Cria o esquema e carrega os dados da NovaTech no PostgreSQL.

    python carregar.py --leads 8000 --seed 42

Os dados vêm do gerador do projeto 01 (pacote novatech, versão fixada no
requirements.txt), então a mesma seed produz o mesmo banco em qualquer
máquina.
"""

import argparse
import io
import time

from novatech.config import Config
from novatech.dirty import dirty
from novatech.generate import generate

from banco import RAIZ, conectar

# ordem de carga: tabela mãe antes da filha, senão a chave estrangeira recusa
ORDEM = ["products", "sales_reps", "campaigns", "leads", "accounts", "contacts",
         "opportunities", "opportunity_stage_history", "opportunity_line_items",
         "subscriptions", "invoices", "tickets", "reviews"]


def copiar(cur, tabela: str, df) -> None:
    """COPY via CSV em memória: ordens de grandeza mais rápido que INSERT por linha."""
    buffer = io.StringIO()
    df.to_csv(buffer, index=False, header=False, lineterminator="\n")
    colunas = ", ".join(f'"{c}"' for c in df.columns)
    with cur.copy(f"COPY {tabela} ({colunas}) FROM STDIN WITH (FORMAT csv)") as copy:
        copy.write(buffer.getvalue())


def carregar(leads: int = 8000, seed: int = 42) -> dict[str, int]:
    cfg = Config(leads=leads, seed=seed)
    dados = generate(cfg)
    # a mesma cópia suja e o mesmo gabarito que o projeto 01 grava em data/raw
    sujos, gabarito = dirty(cfg, dados)
    with conectar() as con, con.cursor() as cur:
        for arquivo in sorted((RAIZ / "esquema").glob("*.sql")):
            cur.execute(arquivo.read_text(encoding="utf-8"))
        for tabela in ORDEM:
            copiar(cur, tabela, dados[tabela])
        copiar(cur, "bruto.leads", sujos["leads"])
        copiar(cur, "bruto.gabarito", gabarito[gabarito["table"] == "leads"])
        cur.execute("ANALYZE")  # estatísticas frescas para o planejador de consultas
    return {t: len(dados[t]) for t in ORDEM} | {"bruto.leads": len(sujos["leads"])}


def main() -> None:
    parser = argparse.ArgumentParser(description="Carrega os dados da NovaTech no PostgreSQL.")
    parser.add_argument("--leads", type=int, default=8000)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()
    inicio = time.perf_counter()
    for tabela, linhas in carregar(args.leads, args.seed).items():
        print(f"{tabela:28s}{linhas:>8d}")
    print(f"Carregado em {time.perf_counter() - inicio:.1f}s")


if __name__ == "__main__":
    main()
