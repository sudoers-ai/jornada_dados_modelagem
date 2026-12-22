# -*- coding: utf-8 -*-
"""
Confere se a documentacao diz a verdade sobre o repositorio.

Ferramenta de quem MANTEM o repositorio. Roda sem banco e sem Docker:

    python3 tests/conferir_docs.py

O que e conferido:
  1. o gabarito (alvos, arquivos e oferta) nao voltou ao repositorio publico;
  2. todo link relativo e toda imagem citada nos .md existe no repositorio.
"""
import os
import re
import sys
from urllib.parse import unquote

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V, R, F = "\033[92m", "\033[91m", "\033[0m"
erros = []


def ler(caminho):
    with open(os.path.join(RAIZ, caminho), encoding="utf-8") as fh:
        return fh.read()


def conferir_sem_gabarito():
    """O gabarito e privado: nem os alvos, nem os arquivos, nem a oferta podem voltar."""
    for pasta, subpastas, nomes in os.walk(RAIZ):
        subpastas[:] = [s for s in subpastas if s not in (".git", "entregas", "chamados", "__pycache__")]
        for nome in sorted(subpastas + nomes):
            rel = os.path.relpath(os.path.join(pasta, nome), RAIZ)
            if "gabarito" in nome.lower() or rel == os.path.join("dashboard", "cards"):
                erros.append("%s: arquivo de gabarito no publico" % rel)
            elif nome.endswith((".md", ".py", ".sh")) and nome in nomes and not rel.startswith(("tests", "carga")):
                if "make gabarito" in ler(rel):
                    erros.append("%s: oferece `make gabarito`" % rel)
    for alvo in re.findall(r"^(gabarito[\w-]*):", ler("Makefile"), re.M):
        erros.append("Makefile: o alvo `make %s` voltou ao publico" % alvo)


def conferir_secao_citada():
    """Quem travou e mandado a uma secao de ajuda que existe."""
    _titulos, _citados = set(), []
    for _raiz, _pastas, _nomes in os.walk(RAIZ):
        _pastas[:] = [p for p in _pastas if p not in {".git", "__pycache__", "saida", "node_modules", ".ipynb_checkpoints"}]
        for _n in _nomes:
            if not _n.endswith((".md", ".py", ".sh")) or _n == "conferir_docs.py":
                continue
            with open(os.path.join(_raiz, _n), encoding="utf-8", errors="replace") as _fh:
                _txt = _fh.read()
            if _n.endswith(".md"):
                _titulos.update(re.sub(r"^\W+", "", t).strip() for t in re.findall(r"^#+[ \t]+(.+)$", _txt, re.M))
            for _s in re.findall(r"Leia\s+o\s+«([^»]+)»\s+d[ao]\s+(?:etapa|curso),", _txt):
                _citados.append((os.path.relpath(os.path.join(_raiz, _n), RAIZ), _s))
    for _arq, _s in _citados:
        if _s not in _titulos:
            erros.append("%s: manda ler o «%s», e nenhuma secao tem esse titulo" % (_arq, _s))


def conferir_links():
    n = 0
    for pasta, _, nomes in os.walk(RAIZ):
        if ".git" in pasta.split(os.sep) or "entregas" in pasta.split(os.sep):
            continue
        for nome in nomes:
            if not nome.endswith(".md"):
                continue
            caminho = os.path.join(pasta, nome)
            texto = open(caminho, encoding="utf-8").read()
            texto = re.sub(r"```.*?```", "", texto, flags=re.S)      # ignora blocos de codigo
            for alvo in re.findall(r"\]\(([^)\s]+)", texto):
                if re.match(r"(https?:|mailto:|#)", alvo):
                    continue
                arquivo = unquote(alvo.split("#")[0])
                if not arquivo:
                    continue
                n += 1
                if not os.path.exists(os.path.normpath(os.path.join(pasta, arquivo))):
                    erros.append("%s: link quebrado -> %s" % (os.path.relpath(caminho, RAIZ), alvo))
    return n


def main():
    conferir_sem_gabarito()
    conferir_secao_citada()
    d = conferir_links()
    print("  links e imagens nos .md ........... %d" % d)
    print()
    if erros:
        for e in erros:
            print("  %s❌%s %s" % (R, F, e))
        print()
        print("%s%d divergencia(s).%s" % (R, len(erros), F))
        return 1
    print("%s✅ Documentacao consistente.%s" % (V, F))
    return 0


if __name__ == "__main__":
    sys.exit(main())
