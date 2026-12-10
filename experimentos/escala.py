"""As consultas aguentam um banco maior? Mede cada uma com 8 mil e com 10 vezes mais leads.

Para cada tamanho: carrega do zero, roda cada consulta 5 vezes e guarda a mediana do tempo no servidor
(EXPLAIN ANALYZE). Uma consulta que cresce muito mais que os dados é a que vai travar o painel primeiro.

    python experimentos/escala.py 8000 80000        # grava resultados/escala.csv
"""
import csv
import json
import statistics
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

from banco import conectar  # noqa: E402
from carregar import carregar  # noqa: E402


def medir(con, sql: str, vezes: int = 5) -> float:
    tempos = []
    for _ in range(vezes):
        plano = con.execute("EXPLAIN (ANALYZE, FORMAT JSON) " + sql).fetchone()[0]
        tempos.append((plano if isinstance(plano, list) else json.loads(plano))[0]["Execution Time"])
    return statistics.median(tempos)


def main(tamanhos: list[int]) -> None:
    linhas = []
    for n in tamanhos:
        contas = carregar(leads=n)
        with conectar() as con:
            for arq in sorted((RAIZ / "consultas").glob("*.sql")):
                ms = medir(con, arq.read_text(encoding="utf-8"))
                linhas.append({"leads": n, "oportunidades": contas["opportunities"], "consulta": arq.stem[:2], "ms": round(ms, 1)})
                print(linhas[-1], flush=True)
    (RAIZ / "resultados").mkdir(exist_ok=True)
    with open(RAIZ / "resultados" / "escala.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(linhas[0]))
        w.writeheader()
        w.writerows(linhas)


if __name__ == "__main__":
    main([int(x) for x in sys.argv[1:]] or [8000, 80000])
