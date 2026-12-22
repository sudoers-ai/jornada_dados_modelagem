# -*- coding: utf-8 -*-
"""
Onde eu parei? Fiz certo?

    python tests/trilha.py status         -> make status
        O resumo de cada etapa da trilha: o que ja esta feito e qual e a
        proxima etapa a fazer.

    python tests/trilha.py conferir N     -> make conferir e=N
        O detalhe de UMA etapa (0 a 9), item por item. Cada ❌ diz, entre
        parenteses, qual trecho do roteiro resolve.

Os dois olham o ESTADO do ambiente (tabelas, linhas, dashboards), e nao o
que voce digitou. Eles so LEEM: nada e alterado nos bancos nem no Metabase.

Este script nao inventa regra nova. Ele reaproveita as conferencias que a
trilha ja usa:
    data_simulator/verificador.py   modelagem x modelo (.dbml)
    tests/validar.py                coerencia dos dados (make validar)
    dashboard/metabase.py           dashboards (make conferir-dashboards)
"""
import contextlib
import glob
import io
import os
import re
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, RAIZ)
sys.path.insert(0, os.path.join(RAIZ, "data_simulator"))
sys.path.insert(0, os.path.join(RAIZ, "dashboard"))
sys.path.insert(0, os.path.join(RAIZ, "tests"))

import psycopg2                                                     # noqa: E402

import metabase as mb                                               # noqa: E402
import validar                                                      # noqa: E402
from functions import N_PEDIDOS_PADRAO                              # noqa: E402
from verificador import BANCOS, conferir, config_conexao, ler_dbml  # noqa: E402

V, A, R, C, N, F = "\033[92m", "\033[93m", "\033[91m", "\033[90m", "\033[1m", "\033[0m"

# (numero, nome curto, titulo, roteiro)
ETAPAS = [
    (0, "ambiente",     "Ambiente",               "README.md"),
    (1, "legado",       "Conhecer o legado",      "modelagem/01_legado/README.md"),
    (2, "demandas",     "As três demandas",       "modelagem/02_demandas/README.md"),
    (3, "transacional", "Evoluir o transacional", "modelagem/03_evolucao_oltp/README.md"),
    (4, "histórico",    "Histórico e streaming",  "data_simulator/README.md"),
    (5, "DW de hoje",   "O DW de hoje",           "modelagem/04_dw_legado/README.md"),
    (6, "dimensional",  "Evoluir o dimensional",  "modelagem/05_evolucao_dw/README.md"),
    (7, "ETL novo",     "O ETL novo",             "etl/README.md"),
    (8, "dashboards",   "Dashboards",             "dashboard/README.md"),
    (9, "validação",    "Regras de validação em SQL", "validacao/README.md"),
]
DESAFIOS = "desafios/desafios.md"
SERVICOS = ("postgres_oltp", "postgres_dw", "metabase_db", "metabase")

# onde, no roteiro da etapa 8, cada dashboard novo e montado
SECAO_DASHBOARD = {"antifraude": "8.9", "logistica": "8.10", "ciclo do pedido": "8.11"}

falhas = avisos = 0


# --------------------------------------------------------------------------
# Saida
# --------------------------------------------------------------------------
def passou(texto):
    print("  %s✅%s %s" % (V, F, texto))


def falhou(texto, itens=1):
    """itens: quantas correcoes este ❌ representa (ex.: 15 pendencias numa linha so)."""
    global falhas
    falhas += itens
    print("  %s❌%s %s" % (R, F, texto))


def lembrete(texto):
    global avisos
    avisos += 1
    print("  %s⚠️ %s %s" % (A, F, texto))


def nota(*linhas):
    """Explicacao que nao e conferencia: nao conta como acerto nem como erro."""
    for linha in linhas:
        print("  %s%s%s" % (C, linha, F))


def detalhe(linhas):
    for linha in linhas:
        print("       %s" % linha)


def plural(n, um, varios):
    return "%d %s" % (n, um if n == 1 else varios)


def lista(nomes):
    return ", ".join(nomes)


# --------------------------------------------------------------------------
# Leitura do ambiente (tudo aqui so le)
# --------------------------------------------------------------------------
def ligar(banco):
    """Conexao somente leitura, ou None se o banco nao responde."""
    try:
        conn = psycopg2.connect(**config_conexao(banco))
    except psycopg2.OperationalError:
        return None
    conn.set_session(readonly=True, autocommit=True)
    return conn


def um(cur, sql, parametros=None):
    cur.execute(sql, parametros)
    return cur.fetchone()[0]


def existe(cur, tabela):
    """existe(cur, 'public.pedidos') ou existe(cur, 'stg.pedidos')"""
    return um(cur, "SELECT to_regclass(%s) IS NOT NULL", (tabela,))


def linhas_de(cur, tabela):
    """Quantas linhas a tabela tem; None se ela nao existe."""
    if not existe(cur, tabela):
        return None
    return um(cur, "SELECT count(*) FROM %s" % tabela)


def tem_coluna(cur, tabela, coluna):
    return um(cur, """SELECT count(*) FROM information_schema.columns
                      WHERE table_schema = 'public' AND table_name = %s AND column_name = %s""",
              (tabela, coluna)) == 1


def tabelas_do_modelo(arquivo):
    return list(ler_dbml(os.path.join(RAIZ, "modelagem", "dbml", arquivo))[0])


def dw_legado_intacto(cur):
    """O DW ainda e o antigo? (a etapa 6 comeca apagando as tabelas stg_*)"""
    return bool(existe(cur, "public.stg_pedidos")) and tem_coluna(cur, "fato_pedidos", "total")


def passos_do_etl():
    """{tabela: numero do passo}, lido dos nomes de etl/sql/NN_tabela.sql"""
    passos = {}
    for caminho in sorted(glob.glob(os.path.join(RAIZ, "etl", "sql", "*.sql"))):
        m = re.match(r"(\d+)_((?:dim|fato)_\w+)\.sql$", os.path.basename(caminho))
        if m:
            passos[m.group(2)] = m.group(1)
    return passos


def metabase_sessao():
    """(sessao, None) ou (None, motivo): 'fora' = nao responde; 'senha' = recusou o login."""
    try:
        if mb.api("GET", "/api/health", limite=5).get("status") != "ok":
            return None, "fora"
    except Exception:                                   # noqa: BLE001
        return None, "fora"
    try:
        return mb.api("POST", "/api/session", {"username": mb.USUARIO, "password": mb.SENHA})["id"], None
    except mb.ErroMetabase:
        return None, "senha"


def coerencia(funcao):
    """Roda uma parte do `make validar` em silencio. Devolve (passaram, linhas dos ❌)."""
    validar.passou = validar.falhou = 0
    saida = io.StringIO()
    with contextlib.redirect_stdout(saida):
        funcao()
    ruins = [l.strip() for l in saida.getvalue().splitlines() if "❌" in l]
    return validar.passou, ruins


def roteiro(e):
    return ETAPAS[e][3]


def precisa_dos_bancos(*bancos):
    """Abre os bancos pedidos; se algum nao responde, avisa e encerra a conferencia."""
    abertos = []
    for b in bancos:
        conn = ligar(b)
        if conn is None:
            falhou("o banco %s não respondeu. Os containers estão no ar? (make status; make subir)"
                   % BANCOS[b]["titulo"])
            return None
        abertos.append(conn)
    return abertos


# Etapa 9: as quatro regras de validacao, na versao CORRETA (esperado, encontrado).
# A conferencia refaz estas contas na hora e compara com a view do aluno; como
# tudo e contado a partir das tabelas, nao depende da data da carga.
REGRAS_VALIDACAO = {
    "todo pedido tem pagamento": (
        "SELECT count(*) FROM pedidos",
        "SELECT count(*) FROM pedidos p WHERE EXISTS "
        "(SELECT 1 FROM pagamentos g WHERE g.id_pedido = p.id)"),
    "todo pedido tem endereço de entrega": (
        "SELECT count(*) FROM pedidos",
        "SELECT count(*) FROM pedidos WHERE id_endereco_entrega IS NOT NULL"),
    "o valor de cada pedido é a soma dos itens": (
        "SELECT 0",
        "SELECT count(*) FROM pedidos p JOIN "
        "(SELECT id_pedido, sum(valor_total) AS soma FROM itens_pedidos GROUP BY id_pedido) i "
        "ON i.id_pedido = p.id WHERE abs(i.soma - p.valor_total) > 0.01"),
    "toda pessoa tem exatamente um endereço principal": (
        "SELECT count(*) FROM pessoas",
        "SELECT count(*) FROM pessoas p WHERE (SELECT count(*) FROM enderecos e "
        "WHERE e.id_pessoa = p.id AND e.is_principal) = 1"),
}


def conferir_validacao(cur):
    """Compara a view validacao.regras do aluno com o calculo feito na hora.

    Devolve (existe_view, resultados):
      existe_view  False se a view nao existe.
      resultados   None se a view existe mas nao da para ler;
                   senao, lista de (regra, ok, mensagem) na ordem de REGRAS_VALIDACAO.
    """
    if not existe(cur, "validacao.regras"):
        return False, []
    try:
        cur.execute("SELECT regra, esperado, encontrado, ok FROM validacao.regras")
        gravado = {r[0]: (r[1], r[2], r[3]) for r in cur.fetchall()}
    except psycopg2.Error:
        return True, None

    viewdef = um(cur, "SELECT pg_get_viewdef('validacao.regras')")

    resultados = []
    for regra, (sql_esp, sql_enc) in REGRAS_VALIDACAO.items():
        if regra not in gravado:
            resultados.append((regra, False, "falta esta regra na view"))
            continue
        if "itens_pedidos" in sql_enc and "itens_pedidos" not in viewdef:
            resultados.append((regra, False, "a regra 3 precisa contar a partir dos itens"))
            continue
        esp, enc = um(cur, sql_esp), um(cur, sql_enc)
        g_esp, g_enc, g_ok = gravado[regra]
        if (g_esp, g_enc) != (esp, enc):
            resultados.append((regra, False,
                               "a view diz esperado=%s, encontrado=%s; o certo é esperado=%s, encontrado=%s"
                               % (g_esp, g_enc, esp, enc)))
        elif g_ok != (enc == esp):
            resultados.append((regra, False, "a coluna ok está errada (ok é encontrado = esperado)"))
        elif enc != esp:
            resultados.append((regra, None,
                               "a sua regra achou um problema nos dados: esperado=%s, encontrado=%s; "
                               "se há um chamado aberto, é ele" % (esp, enc)))
        else:
            resultados.append((regra, True, None))
    return True, resultados


# --------------------------------------------------------------------------
# As etapas
# --------------------------------------------------------------------------
def etapa0(estados):
    # 1) os containers (o estado vem de fora: daqui de dentro nao se enxerga o Docker)
    if estados:
        prontos = [s for s in SERVICOS if estados.get(s) == "healthy"]
        if len(prontos) == len(SERVICOS):
            passou("os 4 serviços estão prontos (healthy): %s" % lista(SERVICOS))
        for s in SERVICOS:
            estado = estados.get(s, "ausente")
            if estado == "healthy":
                continue
            if estado == "starting":
                falhou("serviço %s ainda está iniciando: espere e confira de novo "
                       "(o Metabase leva de 1 a 2 minutos depois do make subir)" % s)
            elif estado == "ausente":
                falhou("serviço %s não foi criado (passo 4 do README: make subir)" % s)
            else:
                falhou("serviço %s está parado (%s). Rode make subir; o motivo aparece em make logs s=%s"
                       % (s, estado, s))

    # 2) o transacional responde e tem o cadastro de partida
    # (servico que nao esta pronto ja foi apontado acima: nao repete o ❌)
    pronto = {s: not estados or estados.get(s) == "healthy" for s in SERVICOS}
    conn = ligar("oltp")
    if conn is None:
        if pronto["postgres_oltp"]:
            falhou("PostgreSQL transacional (OLTP) não respondeu (make logs s=postgres_oltp)")
    else:
        cur = conn.cursor()
        n = {t: linhas_de(cur, "public." + t) or 0 for t in ("categorias", "produtos", "pessoas")}
        if all(n.values()):
            passou("PostgreSQL transacional (OLTP) responde, com o cadastro carregado: "
                   "%(categorias)d categorias, %(produtos)d produtos, %(pessoas)d pessoas" % n)
        else:
            falhou("PostgreSQL transacional (OLTP) responde, mas o cadastro de partida está vazio "
                   "(docs/faq.md: \"Quero recomeçar do zero\")")
        conn.close()

    # 3) o dimensional responde
    conn = ligar("dw")
    if conn is None:
        if pronto["postgres_dw"]:
            falhou("PostgreSQL dimensional (DW) não respondeu (make logs s=postgres_dw)")
    else:
        cur = conn.cursor()
        faltam = [t for t in ("dim_pessoas", "dim_produtos", "fato_pedidos") if not existe(cur, "public." + t)]
        if not faltam:
            passou("PostgreSQL dimensional (DW) responde, com as tabelas dim_pessoas, dim_produtos e fato_pedidos")
        else:
            falhou("PostgreSQL dimensional (DW) responde, mas falta(m) %s (para voltar ao ponto de "
                   "partida do DW: make reset-dw)" % lista(faltam))
        conn.close()

    # 4) o Metabase responde e aceita o usuario padrao
    sessao, motivo = metabase_sessao()
    if sessao:
        passou("Metabase responde e aceita o usuário padrão (%s)" % mb.USUARIO)
    elif motivo == "senha":
        falhou("o Metabase não aceitou o usuário padrão (%s / %s). Se a senha foi trocada, os comandos "
               "dos dashboards não funcionam" % (mb.USUARIO, mb.SENHA))
    elif pronto["metabase"]:
        falhou("o Metabase não respondeu (make logs s=metabase; docs/faq.md)")


def etapa1():
    abertos = precisa_dos_bancos("oltp", "dw")
    if not abertos:
        return
    oltp, dw = (c.cursor() for c in abertos)

    legado = tabelas_do_modelo("01_oltp_legado.dbml")
    faltam = [t for t in legado if not existe(oltp, "public." + t)]
    if not faltam:
        passou("transacional: as %d tabelas do legado estão lá (%s)" % (len(legado), lista(legado)))
    else:
        falhou("transacional: falta(m) a(s) tabela(s) do legado %s (docs/faq.md: \"Baguncei tudo\")"
               % lista(faltam))

    n = {t: linhas_de(oltp, "public." + t) or 0 for t in ("categorias", "produtos", "pessoas")}
    if all(n.values()):
        passou("cadastro carregado: %(categorias)d categorias, %(produtos)d produtos, %(pessoas)d pessoas" % n)
    else:
        falhou("o cadastro de partida está vazio (docs/faq.md: \"Quero recomeçar do zero\")")

    faltam = [t for t in ("dim_pessoas", "dim_produtos", "fato_pedidos") if not existe(dw, "public." + t)]
    if not faltam:
        passou("dimensional: dim_pessoas, dim_produtos e fato_pedidos estão lá")
    else:
        falhou("dimensional: falta(m) %s (para voltar ao ponto de partida do DW: make reset-dw)" % lista(faltam))

    sessao, motivo = metabase_sessao()
    if not sessao:
        falhou("o Metabase não respondeu ou recusou o login (make conferir e=0 mostra o motivo)")
    else:
        nomes = {mb.simples(d["name"]) for d in mb.dashboards_ativos(sessao)}
        herdados = [d for d in ("Transacional",) if mb.simples(d) in nomes]
        if nomes & {mb.simples("Datawehoure"), mb.simples("Data Warehouse")}:
            herdados.append("Datawehoure" if mb.simples("Datawehoure") in nomes else "Data Warehouse")
        if len(herdados) == 2:
            passou("Metabase: os dois dashboards da empresa estão lá (%s)" % lista(herdados))
        else:
            falhou("Metabase: não achei os dois dashboards herdados (docs/faq.md: \"Estraguei os dashboards\")")

    print()
    nota("Esta etapa é de exploração: você só consulta, então ela não deixa rastro no ambiente.",
         "O que foi conferido acima é que o ponto de partida está no lugar. O resto é com você:",
         "a lista \"✅ Antes de seguir\", no fim do roteiro.")


def etapa2():
    nota("Esta etapa é de leitura: nenhum comando muda o ambiente, então não há o que conferir aqui.",
         "A prova desta etapa é a lista \"✅ Antes de seguir\", no fim do roteiro: se você sabe",
         "responder a cada item, pode seguir para a etapa 3.")


def modelagem(banco, e):
    """Etapas 3 e 6: o banco esta igual ao modelo?"""
    abertos = precisa_dos_bancos(banco)
    if not abertos:
        return
    b = BANCOS[banco]
    pend, sobras, resumo = conferir(abertos[0].cursor(), banco)
    modelo = os.path.relpath(b["dbml"], RAIZ)
    if not pend:
        passou("modelagem igual ao modelo (%s): %d tabelas, %d colunas, %d chaves estrangeiras"
               % (modelo, resumo["tabelas"], resumo["colunas"], resumo["fks"]))
    else:
        falhou("%s em relação ao modelo (%s):" % (plural(len(pend), "pendência", "pendências"), modelo),
               itens=len(pend))
        largura = max(len(alvo) for alvo, _ in pend)
        detalhe("%s%-*s%s  %s" % (N, largura, alvo, F, problema) for alvo, problema in pend)
        detalhe(["%sO roteiro mostra o comando de cada uma.%s" % (C, F),
                 "🧭 Travou? Não há gabarito para baixar: os tokens de conhecimento vêm do que você mesmo resolve. Leia o «Se algo deu errado» da etapa, rode `make conferir e=%d` para ver o que falta e peça ajuda na Recepção da Liga (o grupo em que você entra pelo link que o Cogno te envia no privado ao entrar na Liga): cole essa saída e marque o Oráculo. Os colegas ajudam, e o Cogno responde com uma dica enigmática, nunca com a resposta pronta." % b["etapa"]])
    for alvo, problema in sobras:
        lembrete("%s: %s (não impede de seguir)" % (alvo, problema))


def etapa4():
    abertos = precisa_dos_bancos("oltp")
    if not abertos:
        return
    cur = abertos[0].cursor()

    pend, _, _ = conferir(cur, "oltp")
    if pend:
        falhou("a modelagem do transacional ainda tem %s: termine a etapa 3 antes (make conferir e=3)"
               % plural(len(pend), "pendência", "pendências"))
        return

    pedidos = linhas_de(cur, "public.pedidos")
    if not pedidos:
        falhou("o transacional ainda não tem pedidos (4.1 O histórico: make historico)")
        return
    if pedidos < N_PEDIDOS_PADRAO:
        falhou("histórico incompleto: %d pedidos, e o gerador cria %d (4.1 O histórico: "
               "make historico args=--limpar)" % (pedidos, N_PEDIDOS_PADRAO))
        return
    passou("histórico carregado: %d pedidos no transacional" % pedidos)

    certas, ruins = coerencia(validar.validar_oltp)
    if not ruins:
        passou("dados coerentes: as %d conferências do transacional no make validar passaram "
               "(contagens do gerador e integridade entre as tabelas)" % certas)
    else:
        falhou("%d conferência(s) do make validar falharam (Confira com o validador: make validar):" % len(ruins))
        detalhe(ruins)

    if pedidos > N_PEDIDOS_PADRAO:
        passou("streaming rodou: %s além do histórico"
               % plural(pedidos - N_PEDIDOS_PADRAO, "pedido novo", "pedidos novos"))
    else:
        lembrete("o streaming ainda não rodou: nenhum pedido além dos %d do histórico "
                 "(4.3 O streaming: make streaming ciclos=5)" % N_PEDIDOS_PADRAO)


def etapa5():
    abertos = precisa_dos_bancos("oltp", "dw")
    if not abertos:
        return True
    oltp, dw = (c.cursor() for c in abertos)

    if not dw_legado_intacto(dw):
        nota("O seu DW já saiu do legado: a etapa 6 começa esvaziando as tabelas antigas (6.1), e com",
             "isso o que o ETL antigo carregou deixa de existir. Não há mais rastro da etapa 5 para",
             "conferir. Se você seguiu a trilha na ordem, ela ficou para trás: siga em frente.")
        return False

    if not linhas_de(oltp, "public.pedidos"):
        falhou("o transacional não tem pedidos para o ETL antigo carregar: faça a etapa 4 antes "
               "(make conferir e=4)")
        return True

    fato = linhas_de(dw, "public.fato_pedidos")
    if not fato:
        falhou("o DW antigo está vazio: o ETL antigo ainda não rodou (5.2 Rode o ETL antigo: make etl-legado)")
        return True
    passou("ETL antigo rodou: fato_pedidos com %d linhas, dim_pessoas com %d, dim_produtos com %d"
           % (fato, linhas_de(dw, "public.dim_pessoas"), linhas_de(dw, "public.dim_produtos")))

    itens = linhas_de(oltp, "public.itens_pedidos")
    if fato >= itens:
        passou("fato_pedidos tem pelo menos uma linha por item vendido (%d itens no transacional)" % itens)
    else:
        lembrete("fato_pedidos tem %d linhas e o transacional já tem %d itens: entraram pedidos depois "
                 "da carga (normal com o streaming). Para trazer: make etl-legado" % (fato, itens))

    repetidos = um(dw, "SELECT count(*) FROM (SELECT id FROM dim_produtos GROUP BY id HAVING count(*) > 1) x")
    if repetidos:
        passou("Problema 2 reproduzido: %s com mais de uma linha em dim_produtos"
               % plural(repetidos, "produto", "produtos"))
    else:
        lembrete("Problema 2 ainda não reproduzido: nenhum produto repetido em dim_produtos "
                 "(5.4, Problema 2: o UPDATE no produto 1 e o make etl-legado de novo)")

    print()
    nota("O faturamento em dobro (Problema 1) e a pizza de regiões (Problema 3) são observações:",
         "confira pela lista \"✅ Antes de seguir\", no fim do roteiro.")
    return True


def etapa7():
    abertos = precisa_dos_bancos("oltp", "dw")
    if not abertos:
        return
    oltp, dw = (c.cursor() for c in abertos)

    pend, _, _ = conferir(dw, "dw")
    if pend:
        falhou("a modelagem do dimensional ainda tem %s: termine a etapa 6 antes (make conferir e=6)"
               % plural(len(pend), "pendência", "pendências"))
        return

    origem = tabelas_do_modelo("02_oltp_evoluido.dbml")
    antes = falhas

    na_ponte = um(dw, "SELECT count(*) FROM information_schema.foreign_tables WHERE foreign_table_schema = 'oltp'")
    if na_ponte >= len(origem):
        passou("ponte entre os bancos: o DW enxerga as %d tabelas do transacional (schema oltp)" % na_ponte)
    else:
        falhou("ponte entre os bancos: o DW enxerga %d das %d tabelas do transacional "
               "(Passo 00: make etl-passo p=00)" % (na_ponte, len(origem)))

    na_staging = um(dw, "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'stg'")
    if na_staging >= len(origem):
        passou("staging: a fotografia tem as %d tabelas do transacional (schema stg)" % na_staging)
    else:
        falhou("staging: %d das %d tabelas no schema stg (Passo 01: make etl-passo p=01)"
               % (na_staging, len(origem)))

    # na ordem dos passos do ETL (02 dim_tempo ... 12 fato_peso_diario)
    passos = passos_do_etl()
    do_modelo = sorted(tabelas_do_modelo("04_dw_evoluido.dbml"), key=lambda t: passos.get(t, "99"))
    for prefixo, rotulo in (("dim_", "dimensões"), ("fato_", "fatos")):
        cheias = []
        for tabela in do_modelo:
            if not tabela.startswith(prefixo):
                continue
            n = linhas_de(dw, "public." + tabela)
            if n:
                cheias.append("%s %d" % (tabela, n))
            else:
                p = passos.get(tabela, "??")
                falhou("%s está vazia (Passo %s: make etl-passo p=%s)" % (tabela, p, p))
        if cheias:
            passou("%d %s com linhas: %s" % (len(cheias), rotulo, lista(cheias)))

    if falhas > antes:
        nota("Faltou algum passo? `make etl` roda os 13, em ordem, de uma vez.")
        return

    certas, ruins = coerencia(validar.validar_dw)
    if not ruins:
        passou("o DW fecha com a fotografia do transacional: as %d conferências do dimensional no "
               "make validar passaram (nada perdido, nada em dobro)" % certas)
    else:
        falhou("%d conferência(s) do make validar falharam (A prova final: make validar):" % len(ruins))
        detalhe(ruins)

    no_oltp, na_foto = linhas_de(oltp, "public.pedidos"), linhas_de(dw, "stg.pedidos")
    if no_oltp > na_foto:
        lembrete("o transacional já tem %s que o DW ainda não viu: entraram depois da última carga "
                 "(é o streaming trabalhando). Para trazer: make etl"
                 % plural(no_oltp - na_foto, "pedido", "pedidos"))
    else:
        passou("DW em dia com o transacional: %d pedidos nos dois" % no_oltp)


def etapa8():
    sessao, motivo = metabase_sessao()
    if not sessao:
        if motivo == "senha":
            falhou("o Metabase não aceitou o usuário padrão (%s): se a senha foi trocada, não consigo conferir"
                   % mb.USUARIO)
        else:
            falhou("o Metabase não respondeu (make status; ele leva de 1 a 2 minutos para abrir)")
        return

    faltam = mb.fora_de_sincronia(sessao)
    if not faltam:
        passou("Metabase enxerga todas as tabelas e colunas dos dois bancos")
    else:
        mostra = lista(faltam[:4]) + (" e mais %d" % (len(faltam) - 4) if len(faltam) > 4 else "")
        falhou("o Metabase ainda não enxerga tabelas ou colunas novas de %s: %s (8.2: make metabase-sync)"
               % (plural(len(faltam), "tabela", "tabelas"), mostra))

    dashboards = mb.dashboards_ativos(sessao)
    quebrados_pend, quebrados, rodaram = mb.rodar_graficos(sessao, dashboards, eco=False)
    if not quebrados_pend:
        passou("todos os gráficos dos dashboards rodam sem erro (%d gráficos)" % rodaram)
    for painel, grafico, problema in quebrados_pend:
        falhou("dashboard %s, gráfico \"%s\" %s (a receita do conserto está em 8.4)"
               % (painel, grafico, problema))

    pend, opcionais = mb.conferir_estrutura(sessao, dashboards, quebrados)
    antigos = [p for p in pend if p[0] == "gráfico antigo"]
    if not antigos and not quebrados_pend:
        passou("gráficos antigos consertados: nenhum carrega mais o erro de antes")
    for _, nome, problema in antigos:
        falhou("gráfico antigo \"%s\" %s (consertos de 8.5 e 8.6)" % (nome, problema))

    resto = [p for p in pend if p[0] != "gráfico antigo"]
    for _, nome, problema in resto:
        if "renomeie" in problema:
            onde = "8.5, Conserto 1"
        elif "gráfico novo" in problema:
            onde = "8.8"
        else:
            onde = SECAO_DASHBOARD.get(mb.simples(nome), "dashboard/README.md")
        falhou("dashboard %s: %s (%s)" % (nome, problema, onde))
    if not resto:
        passou("dashboard renomeado para Data Warehouse, gráfico novo no Transacional e os %d dashboards "
               "novos no ar (%s)" % (len(mb.DASHBOARDS_NOVOS), lista(d["nome"] for d in mb.DASHBOARDS_NOVOS)))

    for _, nome, problema in opcionais:
        lembrete("gráfico \"%s\" %s (não está em nenhum dashboard: não impede de seguir)" % (nome, problema))

    if falhas:
        nota("🧭 Travou? Não há gabarito para baixar: os tokens de conhecimento vêm do que você mesmo resolve. Leia o «Se algo deu errado» da etapa, rode `make conferir e=8` para ver o que falta e peça ajuda na Recepção da Liga (o grupo em que você entra pelo link que o Cogno te envia no privado ao entrar na Liga): cole essa saída e marque o Oráculo. Os colegas ajudam, e o Cogno responde com uma dica enigmática, nunca com a resposta pronta.")


def etapa9():
    abertos = precisa_dos_bancos("oltp")
    if not abertos:
        return
    cur = abertos[0].cursor()

    pend, _, _ = conferir(cur, "oltp")
    if pend:
        falhou("a modelagem do transacional ainda tem %s: faça a etapa 3 antes (make conferir e=3)"
               % plural(len(pend), "pendência", "pendências"))
        return
    if not linhas_de(cur, "public.pedidos"):
        falhou("o transacional ainda não tem pedidos: faça a etapa 4 antes (make conferir e=4)")
        return

    existe_view, resultados = conferir_validacao(cur)
    if not existe_view:
        falhou("a view validacao.regras ainda não existe: revise a consulta sugerida e rode "
               "`make sql-oltp f=validacao/regras.sql` (validacao/README.md)")
        return
    if resultados is None:
        falhou("não consegui ler validacao.regras: ela precisa ter as colunas "
               "regra, esperado, encontrado e ok")
        return

    for regra, ok, msg in resultados:
        if ok is True:
            passou("regra \"%s\"" % regra)
        elif ok is None:
            lembrete("regra \"%s\": %s" % (regra, msg))
        else:
            falhou("regra \"%s\": %s (revise validacao/regras.sql)" % (regra, msg))


# --------------------------------------------------------------------------
# make conferir e=N
# --------------------------------------------------------------------------
def cmd_conferir(e, estados):
    numero, _, titulo, arquivo = ETAPAS[e]
    print()
    print("%sConferindo a etapa %d - %s%s (%s)" % (N, numero, titulo, F, arquivo))
    print()

    tem_o_que_conferir = True
    try:
        if e == 0:
            etapa0(estados)
        elif e == 1:
            etapa1()
        elif e == 2:
            etapa2()
            tem_o_que_conferir = False
        elif e == 3:
            modelagem("oltp", 3)
        elif e == 4:
            etapa4()
        elif e == 5:
            tem_o_que_conferir = etapa5()
        elif e == 6:
            modelagem("dw", 6)
        elif e == 7:
            etapa7()
        elif e == 8:
            etapa8()
        elif e == 9:
            etapa9()
    except mb.ErroMetabase as erro:
        falhou("o Metabase recusou um pedido: %s" % erro)

    seguinte = roteiro(e + 1) if e + 1 < len(ETAPAS) else DESAFIOS
    print()
    if falhas:
        print("%s%s a corrigir.%s O texto entre parênteses diz como resolver. Roteiro desta etapa: %s"
              % (R, plural(falhas, "item", "itens"), F, arquivo))
        print()
        return 1
    if not tem_o_que_conferir:
        print("%sEtapa %d: nada a conferir no ambiente.%s Roteiro seguinte: %s" % (N, numero, F, seguinte))
    elif avisos:
        print("%s✅ Etapa %d conferida.%s %sVeja %s acima (⚠️).%s Roteiro seguinte: %s"
              % (V, numero, F, A, "o lembrete" if avisos == 1 else "os %d lembretes" % avisos, F, seguinte))
    else:
        print("%s✅ Etapa %d conferida.%s Roteiro seguinte: %s" % (V, numero, F, seguinte))
    print()
    return 0


# --------------------------------------------------------------------------
# make status
# --------------------------------------------------------------------------
def marca(feito):
    return "%s✅%s" % (V, F) if feito else "%s⬜%s" % (C, F)


def item(feito, texto):
    return "%s %s" % (marca(feito), texto)


def cmd_status():
    linhas = {}          # etapa -> texto
    feita = {}           # etapa -> True/False (so as que deixam rastro)

    oltp_conn, dw_conn = ligar("oltp"), ligar("dw")
    sessao, motivo_mb = metabase_sessao()
    linhas[0] = "   ".join([item(oltp_conn is not None, "transacional responde"),
                            item(dw_conn is not None, "dimensional responde"),
                            item(sessao is not None, "Metabase responde")])
    linhas[1] = "%sexploração: não deixa rastro (confira pelo fim do roteiro)%s" % (C, F)
    linhas[2] = "%sleitura: não deixa rastro (confira pelo fim do roteiro)%s" % (C, F)

    if oltp_conn is None or dw_conn is None:
        for e, nome, _, _ in ETAPAS[:1]:
            print("  %s%d %-12s%s  %s" % (N, e, nome, F, linhas[e]))
        print()
        print("  %sOs dois bancos precisam responder para mostrar as etapas (make conferir e=0 diz o motivo).%s"
              % (A, F))
        print()
        return 0
    oltp, dw = oltp_conn.cursor(), dw_conn.cursor()

    # 3) transacional evoluido
    pend_oltp, _, resumo = conferir(oltp, "oltp")
    feita[3] = not pend_oltp
    linhas[3] = item(feita[3], "modelagem igual ao modelo (%d tabelas)" % resumo["tabelas"] if feita[3]
                     else "modelagem igual ao modelo (%s)" % plural(len(pend_oltp), "pendência", "pendências"))

    # 4) historico e streaming
    pedidos = linhas_de(oltp, "public.pedidos") or 0
    feita[4] = feita[3] and pedidos >= N_PEDIDOS_PADRAO
    linhas[4] = "   ".join([
        item(feita[4], "histórico (%d pedidos)" % pedidos if pedidos else "histórico"),
        item(feita[4] and pedidos > N_PEDIDOS_PADRAO, "streaming")])

    # 5) DW legado (so deixa rastro enquanto o DW nao comeca a ser evoluido)
    pend_dw, _, resumo_dw = conferir(dw, "dw")
    if dw_legado_intacto(dw):
        feita[5] = bool(linhas_de(dw, "public.fato_pedidos"))
        repetidos = um(dw, "SELECT count(*) FROM (SELECT id FROM dim_produtos GROUP BY id HAVING count(*) > 1) x")
        linhas[5] = "   ".join([item(feita[5], "ETL antigo carregou o DW"),
                                item(bool(repetidos), "produto duplicado (Problema 2)")])
    else:
        feita[5] = True
        linhas[5] = "%sficou para trás: o DW antigo foi esvaziado na etapa 6%s" % (C, F)

    # 6) dimensional evoluido
    feita[6] = not pend_dw
    linhas[6] = item(feita[6], "modelagem igual ao modelo (%d tabelas)" % resumo_dw["tabelas"] if feita[6]
                     else "modelagem igual ao modelo (%s)" % plural(len(pend_dw), "pendência", "pendências"))

    # 7) ETL novo
    origem = len(tabelas_do_modelo("02_oltp_evoluido.dbml"))
    ponte = um(dw, "SELECT count(*) FROM information_schema.foreign_tables "
                   "WHERE foreign_table_schema = 'oltp'") >= origem
    staging = um(dw, "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'stg'") >= origem
    cheias = {"dim_": feita[6], "fato_": feita[6]}
    if feita[6]:
        for tabela in tabelas_do_modelo("04_dw_evoluido.dbml"):
            if not linhas_de(dw, "public." + tabela):
                cheias[tabela[:tabela.index("_") + 1]] = False
    feita[7] = feita[6] and ponte and staging and cheias["dim_"] and cheias["fato_"]
    linhas[7] = "   ".join([item(feita[6] and ponte, "ponte"), item(feita[6] and staging, "staging"),
                            item(cheias["dim_"], "7 dimensões"), item(cheias["fato_"], "4 fatos")])
    if feita[7] and (linhas_de(oltp, "public.pedidos") or 0) > (linhas_de(dw, "stg.pedidos") or 0):
        linhas[7] += "   %s(há pedidos novos no transacional: make etl)%s" % (C, F)

    # 8) dashboards (sem rodar os graficos: isso e do make conferir e=8)
    if sessao:
        try:
            pend, _ = mb.conferir_estrutura(sessao, mb.dashboards_ativos(sessao))
            sincronizado = not mb.fora_de_sincronia(sessao)
        except mb.ErroMetabase:
            pend, sincronizado, sessao = [], False, None
    if sessao:
        antigos = not [p for p in pend if p[0] == "gráfico antigo" or "renomeie" in p[2]
                       or "gráfico novo" in p[2]]
        pendentes = {mb.simples(p[1]) for p in pend if p[0] == "dashboard"}
        novos = [item(mb.simples(d["nome"]) not in pendentes, d["nome"]) for d in mb.DASHBOARDS_NOVOS]
        feita[8] = sincronizado and not pend
        linhas[8] = "   ".join([item(sincronizado, "Metabase sincronizado"),
                                item(antigos, "antigos consertados")] + novos)
    else:
        feita[8] = None      # nao deu para saber
        linhas[8] = "%so Metabase não respondeu: não deu para olhar os dashboards%s" % (C, F)

    # 9) regras de validação em SQL (só o transacional; não depende do Metabase)
    existe_v, res_v = conferir_validacao(oltp)
    if not existe_v:
        feita[9] = False
        linhas[9] = item(False, "a consulta sugerida ainda não foi revisada")
    elif res_v is None:
        feita[9] = False
        linhas[9] = item(False, "a view validacao.regras está ilegível")
    else:
        erros = sum(1 for _, ok, _ in res_v if ok is False)
        passaram = sum(1 for _, ok, _ in res_v if ok is not False)
        feita[9] = erros == 0
        linhas[9] = item(feita[9], "%d de %d regras de validação ok" % (passaram, len(res_v)))

    for e, nome, _, _ in ETAPAS:
        print("  %s%d %-12s%s  %s" % (N, e, nome, F, linhas[e]))
    print()

    # a proxima etapa a fazer = a primeira das que contam (3, 4, 6, 7 e 9) ainda nao pronta;
    # as etapas 5 e 8 sao extras (opcionais) e nao prendem a conclusao da trilha
    proxima = next((e for e in (3, 4, 6, 7, 9) if not feita[e]), None)
    intocado = len(pend_oltp) == len(conferir_do_zero())
    if proxima is None:
        print("  %s🏁 Trilha guiada concluída.%s Agora são os desafios: %s" % (V, F, DESAFIOS))
    elif proxima == 3 and intocado:
        print("  %s➡️  Você está no começo da trilha.%s As etapas 1 e 2 são de leitura e não deixam rastro:"
              % (N, F))
        print("     se ainda não fez, comece por %s" % roteiro(1))
        print("     se já fez, a próxima é a etapa 3 - %s: %s" % (ETAPAS[3][2], roteiro(3)))
    else:
        print("  %s➡️  Continue na etapa %d - %s:%s %s" % (N, proxima, ETAPAS[proxima][2], F, roteiro(proxima)))
    print("  %sO detalhe de uma etapa, item por item: make conferir e=%d   (de 0 a 9)%s"
          % (C, proxima if proxima is not None else 9, F))
    print()
    return 0


def conferir_do_zero():
    """As pendencias de um transacional que ainda e o legado puro (nada da etapa 3 foi feito)."""
    legado, _ = ler_dbml(os.path.join(RAIZ, "modelagem", "dbml", "01_oltp_legado.dbml"))
    alvo, refs = ler_dbml(BANCOS["oltp"]["dbml"])
    pend = []
    for tabela, m in alvo.items():
        if tabela not in legado:
            pend.append(tabela)
            continue
        pend += [c for c in m["colunas"] if c not in legado[tabela]["colunas"]]
    return pend


# --------------------------------------------------------------------------
def main():
    args = sys.argv[1:]
    if args[:1] == ["status"]:
        return cmd_status()
    if args[:1] == ["conferir"] and len(args) >= 2 and args[1].isdigit() and int(args[1]) < len(ETAPAS):
        estados = dict(par.split("=", 1) for par in args[2].split(",")) if len(args) > 2 else {}
        return cmd_conferir(int(args[1]), estados)
    print("uso: python tests/trilha.py status")
    print("     python tests/trilha.py conferir N [servico=estado,...]     (N de 0 a %d)" % (len(ETAPAS) - 1))
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
