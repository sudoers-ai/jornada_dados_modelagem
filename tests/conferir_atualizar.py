#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
conferir_atualizar.py - o make atualizar recusa com chamado aberto?

Ferramenta de quem MANTEM o repositorio. Roda sem banco, sem Docker e sem
rede. A peca comum liga.mk oferece o alvo 'atualizar', que troca as imagens
e recarrega o momento (APAGA o banco) e por isso deve recusar quando ha um
chamado em andamento. O liga.mk procura o estado em .cenarios.json, mas este
curso guarda os chamados abertos em .cenarios/<c>.aberto (scripts/cenario.sh);
logo o Makefile do curso poe antes do 'atualizar' o guarda-chamados, que olha o
estado que o curso realmente usa.

Este teste monta um Makefile isolado (copia do curso), finge um chamado
aberto (.cenarios/j1.aberto), neutraliza o docker com um stub que nao faz
nada e roda 'make atualizar'. Espera que ele RECUSE (sai != 0 e avisa para
fechar os chamados) ANTES de qualquer pull ou recarga.

    python3 tests/conferir_atualizar.py

Sai com 0 se o alvo recusa, 1 se nao recusa.
"""
import os
import shutil
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AVISO = "Feche o chamado antes: make cenario c=0"      # ensina a sair
RESSALVA = "o que foi feito no banco para o chamado pode ser apagado"


def montar(tmp):
    for nome in ("Makefile", "liga.mk", "liga.versao"):
        shutil.copy(os.path.join(RAIZ, nome), os.path.join(tmp, nome))
    # stub de docker: nenhuma chamada de verdade (sem rede, sem lab)
    binn = os.path.join(tmp, "bin")
    os.makedirs(binn)
    stub = os.path.join(binn, "docker")
    with open(stub, "w", encoding="utf-8") as f:
        f.write("#!/bin/sh\nexit 0\n")
    os.chmod(stub, 0o755)
    return binn


def rodar_atualizar(tmp, binn):
    env = dict(os.environ)
    env["PATH"] = binn + os.pathsep + env.get("PATH", "")
    p = subprocess.run(
        ["make", "atualizar"],
        cwd=tmp, env=env,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        universal_newlines=True,
    )
    return p.returncode, (p.stdout or "") + (p.stderr or "")


def main():
    tmp = tempfile.mkdtemp(prefix="conferir_atualizar_")
    try:
        binn = montar(tmp)

        # 1) com um chamado aberto, atualizar TEM de recusar
        os.makedirs(os.path.join(tmp, ".cenarios"))
        with open(os.path.join(tmp, ".cenarios", "j1.aberto"), "w") as f:
            f.write("2026-01-01T00:00:00\n")
        rc, saida = rodar_atualizar(tmp, binn)
        if rc == 0 or AVISO not in saida or RESSALVA not in saida:
            print("  X com um chamado aberto (.cenarios/j1.aberto), make atualizar nao recusou ou nao ensinou a sair")
            print("conferir_atualizar: REPROVADO")
            return 1

        # 2) sem chamado aberto, atualizar NAO pode recusar
        os.remove(os.path.join(tmp, ".cenarios", "j1.aberto"))
        rc2, saida2 = rodar_atualizar(tmp, binn)
        if AVISO in saida2:
            print("  X make atualizar recusou mesmo SEM chamado aberto")
            print("conferir_atualizar: REPROVADO")
            return 1

        print("conferir_atualizar: aprovado")
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
