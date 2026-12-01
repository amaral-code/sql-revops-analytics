"""Testes das 25 consultas contra um PostgreSQL de verdade.

Carregam o banco com a seed 42 e comparam respostas do SQL com o mesmo
cálculo feito em pandas sobre os dados do gerador. Duas implementações que
concordam são a melhor prova de que o SQL responde o que diz responder.

Precisam das variáveis PG* (no .env ou no ambiente). Sem banco, são pulados.
"""

from decimal import Decimal

import pandas as pd
import psycopg
import pytest

from banco import conectar
from carregar import carregar
from novatech import report
from novatech.config import Config
from novatech.dirty import dirty
from novatech.generate import generate
from responder import PASTA, rodar, selecionar

CFG = Config(leads=8000, seed=42)


@pytest.fixture(scope="session")
def cur():
    try:
        con = conectar()
    except psycopg.OperationalError as erro:
        pytest.skip(f"sem PostgreSQL: {erro}")
    con.close()
    carregar(CFG.leads, CFG.seed)
    with conectar() as con, con.cursor() as cursor:
        yield cursor


@pytest.fixture(scope="session")
def dados():
    return generate(CFG)


@pytest.fixture(scope="session")
def kpis(dados):
    return report.metrics(dados, dirty(CFG, dados)[1])


def consulta(cur, numero: str) -> pd.DataFrame:
    r = rodar(cur, selecionar([numero])[0])
    df = pd.DataFrame(r.linhas, columns=r.colunas)
    # Decimal vira float para comparar com pandas
    return df.apply(lambda s: s.map(lambda v: float(v) if isinstance(v, Decimal) else v))


@pytest.mark.parametrize("arquivo", sorted(p.name for p in PASTA.glob("*.sql")))
def test_toda_consulta_roda_e_responde(cur, arquivo):
    r = rodar(cur, PASTA / arquivo)
    assert r.linhas, "consulta sem resultado"
    assert r.pergunta.endswith("?"), "cabeçalho sem a pergunta de negócio"


def test_sao_27_perguntas():
    assert len(list(PASTA.glob("*.sql"))) == 27


def test_funil_bate_com_o_gerador(cur, kpis):
    df = consulta(cur, "02")
    assert df["chegaram"].tolist() == kpis["funnel"].tolist()


def test_mrr_do_ultimo_mes_bate_com_o_gerador(cur, kpis):
    df = consulta(cur, "10")
    assert df["mrr"].iloc[0] == pytest.approx(kpis["mrr_last"])
    assert df["clientes"].iloc[0] == kpis["active"]


def test_mrr_por_movimentos_bate_com_assinaturas_ativas(cur, dados):
    acumulado = consulta(cur, "12")["mrr_acumulado"].iloc[0]
    ativas = dados["subscriptions"].query("status == 'ativa'")["mrr"].sum()
    assert acumulado == pytest.approx(ativas)
    assert consulta(cur, "14")["mrr"].sum() == pytest.approx(ativas)


def test_churn_soma_todos_os_cancelamentos(cur, dados):
    cancelados = dados["subscriptions"].query("status == 'cancelada'")["account_id"].nunique()
    # a consulta mostra a partir do segundo mês; nenhum cliente cancela no primeiro
    assert consulta(cur, "16")["cancelaram"].sum() == cancelados


def test_win_rate_do_time_bate_com_o_gerador(cur, dados):
    df = consulta(cur, "04")
    opps = dados["opportunities"].dropna(subset=["closed_date"])
    contagem = opps["rep_id"].value_counts()
    elegiveis = opps[opps["rep_id"].isin(contagem[contagem >= 30].index)]
    assert df["fechadas"].sum() == len(elegiveis)
    assert df["ganhas"].sum() == (elegiveis["stage"] == "Fechada Ganha").sum()


def test_cac_bate_com_o_gerador(cur, dados):
    df = consulta(cur, "22").set_index("canal")
    custo = dados["campaigns"].groupby("channel")["cost"].sum()
    pagantes = set(dados["invoices"]["account_id"])
    contas = dados["accounts"][dados["accounts"]["account_id"].isin(pagantes)]
    canal = contas["source_lead_id"].map(dados["leads"].set_index("lead_id")["channel"])
    esperado = (custo / canal.value_counts()).round()
    assert df["cac"].to_dict() == pytest.approx(esperado.reindex(df.index).to_dict())


def test_cross_sell_acha_a_afinidade_programada(cur):
    topo = consulta(cur, "21").iloc[0]
    assert {topo["tem"], topo["tambem_tem"]} == {"NovaCRM Enterprise", "Suporte Premium"}
    assert topo["lift"] > 2


def test_cobertura_total_soma_as_etapas(cur):
    df = consulta(cur, "08").set_index("etapa")
    assert df.loc["Total", "abertas"] == df.drop("Total")["abertas"].sum()


def test_coorte_nao_inventa_zero_para_quem_ainda_nao_chegou(cur):
    ultima = consulta(cur, "15").iloc[-1]
    assert pd.isna(ultima["mes_12_pct"]) and pd.isna(ultima["mes_24_pct"])


@pytest.mark.parametrize("sql,erro", [
    ("UPDATE opportunities SET closed_date = NULL WHERE stage = 'Fechada Ganha'", psycopg.errors.CheckViolation),
    ("UPDATE reviews SET rating = 6", psycopg.errors.CheckViolation),
    ("INSERT INTO contacts VALUES ('CON-X', 'ACC-NAO-EXISTE', 'a', 'b', 'c', NULL, NULL, true, '2026-01-01')",
     psycopg.errors.ForeignKeyViolation),
    ("INSERT INTO invoices SELECT 'INV-X', account_id, invoice_date, 1, 'paga' FROM invoices LIMIT 1",
     psycopg.errors.UniqueViolation),
])
def test_banco_recusa_dado_impossivel(cur, sql, erro):
    with pytest.raises(erro):
        cur.execute(sql)
    cur.connection.rollback()


def test_nrr_e_grr_batem_com_pandas(cur, dados):
    inv = dados["invoices"].assign(mes=lambda d: d["invoice_date"].dt.to_period("M"))
    mrr = inv.groupby(["account_id", "mes"])["amount"].sum()
    fim = inv["mes"].max()
    inicio = mrr.xs(fim - 12, level="mes")
    hoje = mrr.xs(fim, level="mes").reindex(inicio.index, fill_value=0)
    linha = consulta(cur, "26").iloc[0]
    assert linha["mes"] == str(fim)
    assert linha["nrr_pct"] == pytest.approx(round(100 * hoje.sum() / inicio.sum(), 1))
    assert linha["grr_pct"] == pytest.approx(round(100 * hoje.clip(upper=inicio).sum() / inicio.sum(), 1))
    assert (consulta(cur, "26")["grr_pct"] <= consulta(cur, "26")["nrr_pct"]).all()


def test_decis_cobrem_todos_os_clientes_ativos(cur, dados):
    df = consulta(cur, "27")
    ativos = dados["subscriptions"].query("status == 'ativa'")
    assert df["clientes"].sum() == ativos["account_id"].nunique()
    assert df["mrr"].sum() == pytest.approx(ativos["mrr"].sum())
    assert df["acumulado_pct"].iloc[-1] == 100
    assert df["participacao_pct"].is_monotonic_decreasing
