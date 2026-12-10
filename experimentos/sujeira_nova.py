"""A limpeza com sujeira que o gerador não produz: quantos dos casos de tests/test_consultas.py ela acerta.

    python experimentos/sujeira_nova.py        # grava resultados/sujeira_nova.csv (precisa do banco carregado)
"""
import csv
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(RAIZ), str(RAIZ / "tests")]

from test_consultas import SUJEIRA_NOVA, sujar  # noqa: E402

from banco import conectar  # noqa: E402


def main() -> None:
    linhas = []
    with conectar() as con, con.cursor() as cur:
        for nome in SUJEIRA_NOVA:
            obtido, esperado = sujar(cur, nome)
            con.rollback()
            linhas.append({"caso": nome, "esperado": esperado, "obtido": obtido, "acertou": obtido == esperado})
            print(linhas[-1])
    (RAIZ / "resultados").mkdir(exist_ok=True)
    with open(RAIZ / "resultados" / "sujeira_nova.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(linhas[0]))
        w.writeheader()
        w.writerows(linhas)


if __name__ == "__main__":
    main()
