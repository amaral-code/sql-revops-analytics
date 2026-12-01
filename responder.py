"""Roda as consultas de consultas/ e mostra ou grava as respostas.

    python responder.py              # todas, na tela
    python responder.py 04 08        # só algumas
    python responder.py --markdown   # grava RESPOSTAS.md
"""

import argparse
import re
import sys
import time
from dataclasses import dataclass
from decimal import Decimal
from pathlib import Path

from banco import RAIZ, conectar

PASTA = RAIZ / "consultas"
MAX_LINHAS = 15  # o resto fica para quem rodar a consulta


@dataclass
class Resultado:
    arquivo: Path
    pergunta: str
    sql: str
    colunas: list[str]
    linhas: list[tuple]
    ms: float


def pergunta_de(sql: str) -> str:
    """A primeira linha "-- Pergunta:" do arquivo, que pode continuar na seguinte."""
    m = re.search(r"^-- Pergunta: (.+?)(?=\n-- [A-ZÁÉÍÓÚ][\w ]*:|\n[^-])", sql, re.S | re.M)
    return re.sub(r"\s*\n--\s*", " ", m.group(1)).strip() if m else ""


def rodar(cur, arquivo: Path) -> Resultado:
    sql = arquivo.read_text(encoding="utf-8")
    inicio = time.perf_counter()
    cur.execute(sql)
    linhas = cur.fetchall()
    ms = (time.perf_counter() - inicio) * 1000
    colunas = [d.name for d in cur.description]
    return Resultado(arquivo, pergunta_de(sql), sql, colunas, linhas, ms)


def formatar(valor) -> str:
    """Número no formato brasileiro, como o leitor do relatório espera."""
    if valor is None:
        return "sem dado"
    if isinstance(valor, bool) or not isinstance(valor, (int, float, Decimal)):
        return str(valor)
    if isinstance(valor, Decimal):
        casas = max(0, -valor.as_tuple().exponent)  # respeita o ROUND da consulta
    elif isinstance(valor, float):
        casas = 0 if valor.is_integer() else 2  # PERCENTILE_CONT devolve float
    else:
        casas = 0
    texto = f"{valor:,.{casas}f}"
    if isinstance(valor, float) and casas:
        texto = texto.rstrip("0")
    return texto.replace(",", "_").replace(".", ",").replace("_", ".")


def tabela_md(r: Resultado) -> str:
    cabecalho = "| " + " | ".join(r.colunas) + " |\n|" + " --- |" * len(r.colunas) + "\n"
    corpo = "".join("| " + " | ".join(formatar(v) for v in linha) + " |\n"
                    for linha in r.linhas[:MAX_LINHAS])
    resto = f"\n{len(r.linhas) - MAX_LINHAS} linhas a mais.\n" if len(r.linhas) > MAX_LINHAS else ""
    return cabecalho + corpo + resto


def selecionar(numeros: list[str]) -> list[Path]:
    arquivos = sorted(PASTA.glob("*.sql"))
    if numeros:
        arquivos = [a for a in arquivos if a.name[:2] in {n.zfill(2) for n in numeros}]
    return arquivos


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("numeros", nargs="*", help="números das consultas (padrão: todas)")
    parser.add_argument("--markdown", action="store_true", help="grava RESPOSTAS.md")
    args = parser.parse_args()

    with conectar() as con, con.cursor() as cur:
        resultados = [rodar(cur, a) for a in selecionar(args.numeros)]

    if args.markdown:
        partes = ["# Respostas\n\nGerado por `python responder.py --markdown` com os dados da "
                  "seed 42. Cada seção traz a pergunta, o SQL e o resultado.\n"]
        for r in resultados:
            titulo = r.pergunta[:1].upper() + r.pergunta[1:]
            partes.append(f"\n## {r.arquivo.name[:2]}. {titulo}\n\n"
                          f"[`{r.arquivo.name}`](consultas/{r.arquivo.name})\n\n"
                          f"```sql\n{r.sql.strip()}\n```\n\n{tabela_md(r)}")
        (RAIZ / "RESPOSTAS.md").write_text("".join(partes), encoding="utf-8", newline="\n")
        print(f"RESPOSTAS.md com {len(resultados)} consultas")
        return

    for r in resultados:
        print(f"\n== {r.arquivo.name} ({r.ms:.0f} ms) {r.pergunta}")
        largura = [max(len(c), *(len(formatar(l[i])) for l in r.linhas[:MAX_LINHAS])) if r.linhas else len(c)
                   for i, c in enumerate(r.colunas)]
        print("  ".join(c.ljust(w) for c, w in zip(r.colunas, largura)))
        for linha in r.linhas[:MAX_LINHAS]:
            print("  ".join(formatar(v).ljust(w) for v, w in zip(linha, largura)))
        if len(r.linhas) > MAX_LINHAS:
            print(f"... {len(r.linhas) - MAX_LINHAS} linhas a mais")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
