"""Conexão com o PostgreSQL.

A configuração vem das variáveis padrão do PostgreSQL (PGHOST, PGUSER,
PGPASSWORD...), que o psycopg lê sozinho. Localmente elas ficam no .env,
fora do git; no CI vêm do próprio workflow.
"""

import os
from pathlib import Path

import psycopg

RAIZ = Path(__file__).parent


def carregar_env(caminho: Path = RAIZ / ".env") -> None:
    if not caminho.exists():
        return
    for linha in caminho.read_text(encoding="utf-8").splitlines():
        if "=" in linha and not linha.lstrip().startswith("#"):
            chave, valor = linha.split("=", 1)
            os.environ.setdefault(chave.strip(), valor.strip())


def conectar() -> psycopg.Connection:
    carregar_env()
    con = psycopg.connect(options="-c search_path=novatech")
    return con
