# -*- coding: utf-8 -*-
"""
Leitura do MOMENTO congelado da Liga Sudoers (unificacao 2027.1).

O universo canonico desta disciplina deixa de ser gerado na hora: ele passa
a vir do MOMENTO publicado (ghcr.io/sudoers-ai/liga-dados:<MOMENTO>), entregue
num volume em /momento pela familia. Assim todos os cursos leem exatamente a
mesma loja, e o faturamento nao muda de curso para curso.

Este modulo le os CSV congelados de /momento/<MOMENTO>/universo/ e devolve o
MESMO objeto Universo que o gerador canonico produzia (liga_sudoers_gen.py).
A extensao da disciplina (extensao_modelagem.py) continua derivando dele peso,
enderecos, pagamentos, situacoes e transportes - sem mudar nenhum numero.

Conferido byte a byte contra o gerador canonico (semente 42, 500 pessoas,
200 produtos, 5000 pedidos): universo e estender() identicos.
"""
import csv
import json
import os
from datetime import datetime

from gerador.liga_sudoers_gen import gerar_universo, Universo

# arquivos do universo que o momento entrega (sem cabecalho, na ordem do schema)
_COLS = {
    "categorias":            ["id", "descricao", "atributos_esperados"],
    "produtos":              ["id", "id_categoria", "categoria", "descricao",
                              "valor_unit", "atributos", "estoque", "ativo"],
    "pessoas":               ["id", "nome", "sexo", "dt_nasc", "cpf", "email",
                              "telefone", "uf", "cidade", "dispositivo_padrao",
                              "device_id", "created_at"],
    "dispositivos":          ["device_id", "modelo", "so", "qtd_donos", "compartilhado"],
    "pedidos":               ["id", "id_pessoa", "dt_venda", "valor_total", "fraude",
                              "motivo_fraude", "geohash", "lat", "lon", "dispositivo",
                              "device_id", "uf", "telefone"],
    "itens_pedidos":         ["id_pedido", "id_produto", "descricao", "categoria",
                              "qtde", "valor_unit", "valor_total"],
    "eventos":               ["id", "id_pessoa", "ts", "dia", "id_sessao", "tipo_evento",
                              "id_produto", "categoria", "dispositivo", "device_id",
                              "geohash", "duracao_ms"],
    "reviews":               ["id", "id_produto", "id_pessoa", "id_pedido", "nota",
                              "titulo", "comentario", "compra_verificada", "created_at"],
    "aneis_fraude":          ["id_anel", "dispositivo", "device_id", "telefone"],
    "aneis_fraude_membros":  ["id_anel", "id_pessoa"],
}

# parametros do momento canonico (v1-padrao-2026-09)
SEMENTE_MOMENTO = 42
N_PEDIDOS_MOMENTO = 5000


def _b(s):
    return s == "t"


def _dt(s):
    return datetime.fromisoformat(s.replace(" ", "T")).isoformat()


def _rows(diretorio, nome):
    caminho = os.path.join(diretorio, "universo", nome + ".csv")
    with open(caminho, newline="", encoding="utf-8") as fh:
        for linha in csv.reader(fh):
            yield dict(zip(_COLS[nome], linha))


def tem_momento(diretorio):
    """True se o diretorio tem os CSV do universo do momento."""
    if not diretorio:
        return False
    uni = os.path.join(diretorio, "universo")
    return all(os.path.isfile(os.path.join(uni, nome + ".csv")) for nome in _COLS)


def carregar_universo(diretorio):
    """Reconstroi o Universo canonico a partir dos CSV congelados do momento."""
    u = Universo(semente=SEMENTE_MOMENTO)

    for r in _rows(diretorio, "categorias"):
        u.categorias.append({"id": int(r["id"]), "descricao": r["descricao"],
                             "atributos_esperados": json.loads(r["atributos_esperados"])})

    for r in _rows(diretorio, "produtos"):
        u.produtos.append({"id": int(r["id"]), "id_categoria": int(r["id_categoria"]),
                           "categoria": r["categoria"], "descricao": r["descricao"],
                           "valor_unit": float(r["valor_unit"]), "atributos": json.loads(r["atributos"]),
                           "estoque": int(r["estoque"]), "ativo": _b(r["ativo"])})

    for r in _rows(diretorio, "pessoas"):
        u.pessoas.append({"id": int(r["id"]), "nome": r["nome"], "sexo": r["sexo"],
                          "dt_nasc": r["dt_nasc"], "cpf": r["cpf"], "email": r["email"],
                          "telefone": r["telefone"], "uf": r["uf"], "cidade": r["cidade"],
                          "dispositivo_padrao": r["dispositivo_padrao"], "device_id": r["device_id"],
                          "created_at": _dt(r["created_at"])})

    for r in _rows(diretorio, "dispositivos"):
        u.dispositivos.append({"device_id": r["device_id"], "modelo": r["modelo"], "so": r["so"],
                               "qtd_donos": int(r["qtd_donos"]), "compartilhado": _b(r["compartilhado"])})

    itens = {}
    for r in _rows(diretorio, "itens_pedidos"):
        itens.setdefault(int(r["id_pedido"]), []).append({
            "id_produto": int(r["id_produto"]), "descricao": r["descricao"], "categoria": r["categoria"],
            "qtde": int(r["qtde"]), "valor_unit": float(r["valor_unit"]), "valor_total": float(r["valor_total"])})

    for r in _rows(diretorio, "pedidos"):
        pid = int(r["id"])
        u.pedidos.append({
            "id": pid, "id_pessoa": int(r["id_pessoa"]), "dt_venda": _dt(r["dt_venda"]),
            "valor_total": float(r["valor_total"]), "itens": itens.get(pid, []),
            "auditoria": {"geohash": r["geohash"], "lat": float(r["lat"]), "lon": float(r["lon"]),
                          "dispositivo": r["dispositivo"], "device_id": r["device_id"],
                          "uf": r["uf"], "telefone": r["telefone"]},
            "fraude": _b(r["fraude"]), "motivo_fraude": (r["motivo_fraude"] or None)})
    # o gerador guarda os pedidos ordenados por dt_venda (ordenacao estavel,
    # os CSV ja vem por id): reproduzimos a mesma ordem em memoria.
    u.pedidos.sort(key=lambda p: p["dt_venda"])

    membros = {}
    for r in _rows(diretorio, "aneis_fraude_membros"):
        membros.setdefault(int(r["id_anel"]), []).append(int(r["id_pessoa"]))
    for r in _rows(diretorio, "aneis_fraude"):
        ia = int(r["id_anel"])
        u.aneis_fraude.append({"id_anel": ia, "dispositivo": r["dispositivo"], "device_id": r["device_id"],
                               "telefone": r["telefone"], "membros": sorted(membros.get(ia, []))})

    for r in _rows(diretorio, "eventos"):
        u.eventos.append(r)
    for r in _rows(diretorio, "reviews"):
        u.reviews.append(r)

    return u


def diretorio_do_momento():
    """O /momento/<MOMENTO> montado pela familia, ou None se nao houver."""
    base = os.environ.get("LIGA_MOMENTO_DIR") or os.environ.get("MOMENTO_DIR")
    if base and tem_momento(base):
        return base
    return None


def obter_universo(semente=SEMENTE_MOMENTO, n_pedidos=N_PEDIDOS_MOMENTO):
    """Le o momento congelado quando ele esta montado e os parametros sao os
    do momento canonico; senao, gera (ex.: tamanho de universo customizado)."""
    diretorio = diretorio_do_momento()
    if diretorio and semente == SEMENTE_MOMENTO and n_pedidos == N_PEDIDOS_MOMENTO:
        print("  (lendo o momento congelado em %s)" % diretorio)
        return carregar_universo(diretorio)
    return gerar_universo(semente=semente, n_pedidos=n_pedidos)
