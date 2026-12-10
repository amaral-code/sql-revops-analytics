"""As consultas e as checagens só foram vistas na seed 42. Elas aguentam outros bancos?

Para cada seed: carrega o banco do zero, roda as 27 consultas (erro ou não), as 8 checagens de qualidade (quantas
violações) e o acerto da limpeza contra o gabarito. Um erro numa seed é um defeito do SQL que a 42 escondia.

    python experimentos/robustez_seeds.py 1 2 3 ...    # grava resultados/robustez_seeds.csv
"""
import csv
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

from banco import conectar  # noqa: E402
from carregar import carregar  # noqa: E402


def rodar(seed: int) -> list[dict]:
    carregar(seed=seed)
    linhas = []
    with conectar() as con:
        for pasta in ("consultas", "qualidade"):
            for arq in sorted((RAIZ / pasta).glob("*.sql")):
                try:
                    with con.transaction():
                        r = con.execute(arq.read_text(encoding="utf-8")).fetchall()
                    linhas.append({"seed": seed, "arquivo": f"{pasta}/{arq.stem}", "resultado": "ok", "linhas": len(r), "erro": ""})
                except Exception as e:  # noqa: BLE001 - o erro é o que se mede
                    linhas.append({"seed": seed, "arquivo": f"{pasta}/{arq.stem}", "resultado": "erro", "linhas": "",
                                   "erro": str(e).splitlines()[0][:160]})
        with con.transaction():
            r = con.execute((RAIZ / "limpeza" / "acerto_contra_gabarito.sql").read_text(encoding="utf-8"))
            nomes = [d.name for d in r.description]
            for x in r.fetchall():
                d = dict(zip(nomes, x, strict=True))
                linhas.append({"seed": seed, "arquivo": "limpeza/" + str(d[nomes[0]]), "resultado": "ok",
                               "linhas": " ".join(f"{k}={v}" for k, v in list(d.items())[1:]), "erro": ""})
    return linhas


def main(seeds: list[int]) -> None:
    todas = []
    for s in seeds:
        todas += rodar(s)
        ruins = [x for x in todas if x["seed"] == s and (x["resultado"] == "erro" or (x["arquivo"].startswith("qualidade") and x["linhas"]))]
        print(f"seed {s}: {len(ruins)} problemas", [(x['arquivo'], x['linhas'] or x['erro']) for x in ruins], flush=True)
    (RAIZ / "resultados").mkdir(exist_ok=True)
    with open(RAIZ / "resultados" / "robustez_seeds.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(todas[0]))
        w.writeheader()
        w.writerows(todas)


if __name__ == "__main__":
    main([int(x) for x in sys.argv[1:]] or [42])
