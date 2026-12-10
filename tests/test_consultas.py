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
from novatech import report
from novatech.config import Config
from novatech.dirty import dirty
from novatech.generate import generate

from banco import RAIZ, conectar
from carregar import carregar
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


# ---------- checagens de qualidade ----------

QUALIDADE = RAIZ / "qualidade"

# Para cada checagem, um erro plantado que ela precisa achar. Sem isso, uma
# checagem quebrada que nunca devolve nada passaria por "dados limpos".
ERRO_PLANTADO = {
    "01": "UPDATE opportunities SET amount = amount + 100 "
          "WHERE opportunity_id = (SELECT MIN(opportunity_id) FROM opportunities)",
    "02": "DELETE FROM invoices WHERE invoice_id = (SELECT i.invoice_id FROM invoices AS i "
          "WHERE EXISTS (SELECT 1 FROM invoices j WHERE j.account_id = i.account_id AND j.invoice_date > i.invoice_date) "
          "AND EXISTS (SELECT 1 FROM invoices k WHERE k.account_id = i.account_id AND k.invoice_date < i.invoice_date) "
          "ORDER BY i.invoice_id LIMIT 1)",
    "03": "INSERT INTO reviews SELECT 'REV-PLANTADA', account_id, end_date + 1, 3, 'depois de cancelar' "
          "FROM subscriptions WHERE status = 'cancelada' ORDER BY subscription_id LIMIT 1",
    "04": "UPDATE subscriptions SET status = 'ativa', end_date = NULL WHERE subscription_id = ("
          "SELECT MIN(s.subscription_id) FROM subscriptions AS s WHERE s.status = 'cancelada' AND EXISTS ("
          "SELECT 1 FROM subscriptions t WHERE t.account_id = s.account_id AND t.subscription_id <> s.subscription_id))",
    "05": "DELETE FROM opportunity_stage_history WHERE stage = 'Descoberta' AND opportunity_id = ("
          "SELECT MIN(opportunity_id) FROM opportunities WHERE stage = 'Fechada Ganha')",
    "06": "UPDATE leads SET status = 'descartado', converted_date = NULL "
          "WHERE lead_id = (SELECT MIN(source_lead_id) FROM accounts)",
    "07": "UPDATE contacts SET is_primary = false "
          "WHERE contact_id = (SELECT MIN(contact_id) FROM contacts WHERE is_primary)",
    "08": "UPDATE invoices SET amount = amount + 10 WHERE invoice_id = (SELECT MIN(invoice_id) FROM invoices)",
}


def problemas(cur, numero: str) -> list:
    arquivo = next(QUALIDADE.glob(f"{numero}_*.sql"))
    cur.execute(arquivo.read_text(encoding="utf-8"))
    return cur.fetchall()


def test_toda_checagem_tem_erro_plantado():
    assert sorted(p.name[:2] for p in QUALIDADE.glob("*.sql")) == sorted(ERRO_PLANTADO)


@pytest.mark.parametrize("numero", sorted(ERRO_PLANTADO))
def test_dados_passam_na_checagem(cur, numero):
    assert problemas(cur, numero) == []


@pytest.mark.parametrize("numero", sorted(ERRO_PLANTADO))
def test_checagem_acha_o_erro_plantado(cur, numero):
    try:
        cur.execute(ERRO_PLANTADO[numero])
        assert cur.rowcount == 1, "o erro plantado precisa atingir uma linha"
        assert len(problemas(cur, numero)) >= 1
    finally:
        cur.connection.rollback()


# ---------- limpeza dos leads sujos ----------

def test_limpeza_tira_todas_as_duplicatas(cur, dados):
    cur.execute("SELECT COUNT(*) FROM bruto.leads_limpos WHERE duplicado_de IS NULL")
    assert cur.fetchone()[0] == len(dados["leads"])


def test_limpeza_acerta_o_gabarito(cur):
    sql = (RAIZ / "limpeza" / "acerto_contra_gabarito.sql").read_text(encoding="utf-8")
    cur.execute(sql)
    linhas = cur.fetchall()
    assert len(linhas) == 6
    for problema, no_gabarito, marcados, acertos, precisao, recall in linhas:
        assert no_gabarito > 0, problema
        assert precisao == 100 and recall == 100, (problema, marcados, acertos)


def test_telefones_limpos_tem_um_formato_so(cur):
    cur.execute("SELECT COUNT(*) FROM bruto.leads_limpos "
                r"WHERE telefone IS NULL OR telefone !~ '^\+55[0-9]{11}$'")
    assert cur.fetchone()[0] == 0


# ---------- camada de views ----------

def test_vw_clientes_bate_com_as_assinaturas(cur, dados):
    cur.execute("SELECT COUNT(*), COUNT(*) FILTER (WHERE ativo), SUM(mrr_atual) FROM vw_clientes")
    clientes, ativos, mrr = cur.fetchone()
    subs = dados["subscriptions"]
    assert clientes == dados["invoices"]["account_id"].nunique()
    assert ativos == subs.query("status == 'ativa'")["account_id"].nunique()
    assert float(mrr) == pytest.approx(subs.query("status == 'ativa'")["mrr"].sum())


def test_vw_oportunidades_reproduz_o_funil(cur, kpis):
    cur.execute("SELECT COUNT(*) FILTER (WHERE chegou_qualificacao), COUNT(*) FILTER (WHERE chegou_descoberta), "
                "COUNT(*) FILTER (WHERE chegou_proposta), COUNT(*) FILTER (WHERE chegou_negociacao), "
                "COUNT(*) FILTER (WHERE ganhou) FROM vw_oportunidades")
    assert list(cur.fetchone()) == kpis["funnel"].tolist()


def test_vw_mrr_mensal_bate_com_a_consulta_10(cur):
    cur.execute("SELECT mrr, clientes FROM vw_mrr_mensal ORDER BY mes DESC LIMIT 1")
    mrr, clientes = cur.fetchone()
    linha = consulta(cur, "10").iloc[0]
    assert float(mrr) == linha["mrr"] and clientes == linha["clientes"]


# ---------- limpeza contra sujeira que o gerador não produz ----------
# O acerto de 100% do gabarito mede a sujeira que o gerador sabe fazer. Formulário de verdade traz outras:
# tab e quebra de linha de copiar e colar, espaço não separável (U+00A0), telefone fixo, setor em branco.
# Cada caso copia um lead limpo, suja um campo e diz o que a limpeza tem de devolver.

SUJEIRA_NOVA = {
    # nome: (coluna, como sujar, coluna da view, o que se espera, é duplicata do original?)
    "e-mail com tab no fim": ("email", lambda v: v + "\t", "duplicado_de", "original", True),
    "e-mail com quebra de linha no fim": ("email", lambda v: v + "\r\n", "duplicado_de", "original", True),
    "e-mail com espaço não separável": ("email", lambda v: " " + v, "duplicado_de", "original", True),
    "telefone fixo": ("phone", lambda v: "(11) 3456-7890", "telefone", "+551134567890", False),
    "empresa com espaço não separável": ("company", lambda v: "Acme  Ltda", "empresa", "Acme Ltda", False),
    "setor em branco": ("industry", lambda v: "", "setor_faltando", True, False),
    "setor só com espaços": ("industry", lambda v: "   ", "setor_faltando", True, False),
}


def sujar(cur, nome: str):
    coluna, mudar, saida, esperado, duplicata = SUJEIRA_NOVA[nome]
    cur.execute("SELECT * FROM bruto.leads WHERE email IS NOT NULL AND phone IS NOT NULL ORDER BY lead_id LIMIT 1")
    nomes = [d.name for d in cur.description]
    linha = dict(zip(nomes, cur.fetchone(), strict=True))
    original = linha["lead_id"]
    linha |= {"lead_id": "LEAD-Z00001", coluna: mudar(linha[coluna])}
    if not duplicata:
        linha["email"] = "sujeira.nova@exemplo.com.br"
    cur.execute(f"INSERT INTO bruto.leads ({', '.join(nomes)}) VALUES ({', '.join(['%s'] * len(nomes))})", list(linha.values()))
    cur.execute(f"SELECT {saida} FROM bruto.leads_limpos WHERE lead_id = 'LEAD-Z00001'")
    return cur.fetchone()[0], (original if esperado == "original" else esperado)


@pytest.mark.xfail(strict=True, reason="btrim só corta espaço comum, telefone fixo é descartado e setor em branco não é vazio")
@pytest.mark.parametrize("nome", SUJEIRA_NOVA)
def test_limpeza_aguenta_sujeira_que_o_gerador_nao_faz(cur, nome):
    try:
        obtido, esperado = sujar(cur, nome)
        assert obtido == esperado
    finally:
        cur.connection.rollback()
