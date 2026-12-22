# ==========================================================================
# Liga Sudoers - Modelagem de Dados - atalhos
#
#   make ajuda      lista tudo
#
# Nada aqui e obrigatorio: todo `make` corresponde a um comando `docker`
# que esta escrito em docs/comandos.md. O Makefile so poupa digitacao.
#
# Dois atalhos acompanham a trilha inteira:
#   make status          onde eu parei?  (os servicos e o resumo de cada etapa)
#   make conferir e=N    fiz certo?      (uma etapa, item por item)
# ==========================================================================
.DEFAULT_GOAL := ajuda
SHELL := /bin/bash

DC    := docker compose

# Familia de imagens e momento de dados (peca comum: NAO edite liga.mk).
# liga.mk le liga.versao (FAMILIA e MOMENTO) e exporta as duas para o compose.
# Alvos de familia/momento: instalar, atualizar, restaurar-momento,
# conferir-momento, liga-momento-instalado. O "banco" cujo momento o liga.mk
# cuida e o transacional; o momento congelado (os CSV do universo) e lido
# pelo gerador do curso (ver gerador/momento_loader.py).
LIGA_SERVICO_BANCO := postgres_oltp
LIGA_VOLUME_BANCO  := pgdata_oltp
LIGA_DB_USER       := sudoers
LIGA_DB_NAME       := liga_sudoers
LIGA_CMD_MOMENTO    = $(DC) --progress quiet run --rm -T ferramentas sh -lc 'ls /momento 2>/dev/null | head -1'
# Aqui o momento nao vem de uma tabela do banco: vem da pasta /momento da caixa de
# ferramentas. Nao existe "base de antes do momento"; se a leitura veio vazia, o
# problema e Docker fechado ou imagem ausente. Por isso este comando sempre falha, e o
# conferir-momento diz "Ele esta no ar? (make subir)". Acompanha o LIGA_CMD_MOMENTO.
LIGA_CMD_BANCO_RESPONDE := false
include liga.mk

# Sobrescreve o instalar do liga.mk: o "docker compose pull" de lá pula os serviços com
# profile, e aqui o instalar baixa também a caixa de ferramentas e os dados da Liga, como o
# README diz. Se o download falhar, o scripts/plano_b.sh diz o motivo; ele só segue quando
# todas as imagens do curso já estão no computador. Nada é construído localmente.
instalar:
	@$(DC) --profile ferramentas pull || bash scripts/plano_b.sh

FERR  := $(DC) --progress quiet run --rm ferramentas
PSQL_OLTP := psql -P pager=off -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers
PSQL_DW   := psql -P pager=off -v ON_ERROR_STOP=1 -U sudoers -d liga_sudoers_dw
# silencia os NOTICE ("ja existe, pulando") nos comandos de manutencao
QUIETO    := -e PGOPTIONS=--client-min-messages=warning

# Cria o .env na primeira vez (so para voce poder trocar uma porta ocupada).
$(shell [ -f .env ] || cp .env.example .env 2>/dev/null)

.PHONY: ajuda verificar subir status conferir derruba limpar logs consertar diagnostico \
        psql-oltp psql-dw sql-oltp sql-dw conferir-oltp conferir-dw cenario dica cenarios testar-cenarios \
        historico streaming streaming-fundo streaming-parar streaming-logs \
        etl-legado etl etl-passo validar metabase-sync conferir-dashboards \
        gabarito-oltp gabarito-dw gabarito-dashboards reset-oltp reset-dw \
        testar-docs testar-sem-solucao testar-com-solucao atualizar guarda-prova solucoes-existem

ajuda:  ## mostra esta ajuda
	@echo ""
	@echo "  Liga Sudoers - Modelagem de Dados"
	@echo "  ---------------------------------------------------------------"
	@grep -hE '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[1m%-22s\033[0m %s\n", $$1, $$2}'
	@echo ""
	@echo "  Etapas do make conferir: 0 ambiente, 1 legado, 2 demandas, 3 transacional,"
	@echo "  4 historico e streaming, 5 DW de hoje, 6 dimensional, 7 ETL novo, 8 dashboards,"
	@echo "  9 regras de validacao em SQL"
	@echo ""

# ---------------------------------------------------------------- ambiente
verificar:   ## confere Docker, portas e memoria ANTES de subir
	@bash scripts/verificar.sh

subir: .liga.lock liga-aviso  ## sobe os bancos e o Metabase e espera ficarem prontos
	$(DC) up -d
	@echo "aguardando os containers ficarem prontos (o Metabase leva 1 a 2 minutos)..."
	@bash scripts/esperar.sh tudo
	@echo ""
	@echo "  Tudo no ar."
	@echo "  Primeira vez? Continue em modelagem/01_legado/README.md"
	@echo "  Voltando?     make status mostra onde voce parou"
	@echo ""

status:      ## onde eu parei? os servicos e o que ja foi feito em cada etapa
	@bash scripts/status.sh

conferir:    ## fiz certo? uma etapa (make conferir e=3) ou um chamado (make conferir c=j1)
	@if [ -n "$(c)" ]; then bash scripts/cenario.sh conferir "$(c)"; else bash scripts/conferir.sh $(e); fi

derruba:     ## para os containers (MANTEM os dados)
	$(DC) --profile streaming --profile ferramentas down

limpar:      ## para tudo e APAGA os dados (recomeca do zero)
	@SIM=$(SIM) bash scripts/limpar.sh

logs:        ## segue os logs de um servico (make logs s=metabase)
	$(DC) logs -f $(s)

consertar:   ## recria os containers (NAO apaga os dados)
	$(DC) up -d --force-recreate
	@bash scripts/esperar.sh tudo

diagnostico: ## junta tudo que o instrutor precisa para te ajudar
	@bash scripts/diagnostico.sh

# ------------------------------------------------------------------ bancos
psql-oltp:   ## abre o psql no banco TRANSACIONAL (saia com \q)
	@docker exec -it modelagem_oltp $(PSQL_OLTP)

psql-dw:     ## abre o psql no banco DIMENSIONAL (saia com \q)
	@docker exec -it modelagem_dw $(PSQL_DW)

sql-oltp:    ## roda um arquivo .sql no TRANSACIONAL (make sql-oltp f=caminho.sql)
	@test -n "$(f)" || (echo "uso: make sql-oltp f=caminho/do/arquivo.sql" && exit 1)
	@docker exec -i modelagem_oltp $(PSQL_OLTP) -f /repo/$(f)

sql-dw:      ## roda um arquivo .sql no DIMENSIONAL (make sql-dw f=caminho.sql)
	@test -n "$(f)" || (echo "uso: make sql-dw f=caminho/do/arquivo.sql" && exit 1)
	@docker exec -i modelagem_dw $(PSQL_DW) -f /repo/$(f)

# ------------------------------------------------- conferencia da modelagem
conferir-oltp: ## compara o SEU transacional com o modelo (DBML)
	@bash scripts/esperar.sh
	@$(FERR) python data_simulator/verificador.py oltp

conferir-dw:   ## compara o SEU dimensional com o modelo (DBML)
	@bash scripts/esperar.sh
	@$(FERR) python data_simulator/verificador.py dw

# ---------------------------------------------------------- geracao de dados
historico:   ## gera o historico de pedidos (so roda se o OLTP estiver certo)
	@bash scripts/esperar.sh
	@$(FERR) python data_simulator/liga_sudoers_historico.py $(n) $(args)

streaming:   ## gera dados continuamente (Ctrl+C para parar; ciclos=N para limitar)
	@bash scripts/esperar.sh
	@$(FERR) python data_simulator/liga_sudoers_streaming.py $(if $(ciclos),--ciclos $(ciclos)) $(if $(intervalo),--intervalo $(intervalo)) $(args)

streaming-fundo:  ## liga o streaming em segundo plano
	@bash scripts/esperar.sh
	@$(DC) --progress quiet --profile streaming up -d streaming
	@echo "streaming ligado em segundo plano. Acompanhe: make streaming-logs | Pare: make streaming-parar"

streaming-logs:   ## acompanha o streaming em segundo plano
	@$(DC) --profile streaming logs -f --tail 30 streaming

streaming-parar:  ## desliga o streaming em segundo plano
	@$(DC) --profile streaming rm -sf streaming >/dev/null 2>&1 || true
	@echo "streaming desligado."

# --------------------------------------------------------------------- ETL
etl-legado:  ## roda o ETL ANTIGO (carrega o DW legado)
	@bash scripts/esperar.sh
	@docker exec -i modelagem_dw $(PSQL_DW) -q -f /repo/etl/sql/00_conexao_oltp.sql
	@docker exec -i modelagem_dw $(PSQL_DW) -f /repo/etl/legado/etl_legado.sql

etl: conferir-dw  ## roda o ETL NOVO inteiro (so roda se o DW estiver certo)
	@for f in etl/sql/*.sql; do \
	  echo ""; echo "▶ $$f"; \
	  docker exec -i modelagem_dw $(PSQL_DW) -f /repo/$$f || { echo ""; echo "❌ o ETL parou em $$f"; exit 1; }; \
	done
	@echo ""
	@echo "✅ ETL concluido."

etl-passo:   ## roda UM passo do ETL novo (make etl-passo p=08)
	@test -n "$(p)" || (echo "uso: make etl-passo p=08" && exit 1)
	@f=$$(ls etl/sql/$(p)_*.sql 2>/dev/null | head -1); \
	 test -n "$$f" || { echo "nao achei etl/sql/$(p)_*.sql"; exit 1; }; \
	 echo "▶ $$f"; docker exec -i modelagem_dw $(PSQL_DW) -f /repo/$$f

# ----------------------------------------------------------------- validacao
validar:     ## confere se OLTP e DW estao coerentes (o seu guia de evidencias)
	@bash scripts/esperar.sh
	@$(FERR) python tests/validar.py $(args)

metabase-sync: ## pede ao Metabase para reler as tabelas dos dois bancos
	@$(FERR) python dashboard/metabase.py sync

conferir-dashboards: ## roda todos os graficos e diz o que falta nos dashboards
	@$(FERR) python dashboard/metabase.py conferir

# ----------------------------------------------------------------- gabaritos
gabarito-oltp: ## aplica a RESPOSTA da evolucao do transacional
	@docker exec -i $(QUIETO) modelagem_oltp $(PSQL_OLTP) -q -f /repo/modelagem/ddl/gabarito/oltp_evolucao.sql
	@$(FERR) python data_simulator/verificador.py oltp || { \
	  echo "   O gabarito so ACRESCENTA o que falta: ele nao desfaz uma coluna criada com"; \
	  echo "   tipo ou obrigatoriedade diferente do modelo. Corrija as linhas acima, ou"; \
	  echo "   recomece o transacional do zero (APAGA os pedidos):"; \
	  echo "       make reset-oltp && make gabarito-oltp && make historico"; \
	  echo ""; exit 1; }

gabarito-dw:   ## aplica a RESPOSTA da evolucao do dimensional
	@docker exec -i $(QUIETO) modelagem_dw $(PSQL_DW) -q -f /repo/modelagem/ddl/gabarito/dw_evolucao.sql
	@$(FERR) python data_simulator/verificador.py dw || { \
	  echo "   O gabarito so ACRESCENTA o que falta: ele nao desfaz uma coluna criada com"; \
	  echo "   tipo ou obrigatoriedade diferente do modelo. Corrija as linhas acima, ou"; \
	  echo "   recomece o dimensional do zero (ele e reconstruido pelo ETL):"; \
	  echo "       make reset-dw && make gabarito-dw && make etl"; \
	  echo ""; exit 1; }

gabarito-dashboards: ## aplica a RESPOSTA dos dashboards no Metabase
	@$(FERR) python dashboard/metabase.py gabarito

reset-oltp:  ## volta o TRANSACIONAL ao legado (APAGA os dados dele)
	@echo "Voltando o transacional para a modelagem legada..."
	@$(MAKE) --no-print-directory streaming-parar
	@docker exec -i $(QUIETO) modelagem_oltp $(PSQL_OLTP) -q -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
	@docker exec -i $(QUIETO) modelagem_oltp $(PSQL_OLTP) -q -f /repo/modelagem/ddl/legado/01_oltp_schema.sql
	@docker exec -i $(QUIETO) modelagem_oltp $(PSQL_OLTP) -q -f /repo/modelagem/ddl/legado/02_oltp_dados_base.sql >/dev/null
	@echo "✅ transacional de volta ao legado (6 tabelas, sem pedidos)."

reset-dw:    ## volta o DIMENSIONAL ao legado (APAGA os dados dele)
	@echo "Voltando o dimensional para a modelagem legada..."
	@docker exec -i $(QUIETO) modelagem_dw $(PSQL_DW) -q -c "DROP SCHEMA IF EXISTS stg CASCADE; DROP SCHEMA IF EXISTS oltp CASCADE; DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
	@docker exec -i $(QUIETO) modelagem_dw $(PSQL_DW) -q -f /repo/modelagem/ddl/legado/03_dw_schema.sql
	@echo "✅ dimensional de volta ao legado (vazio)."

# ---------------------------------------------------------- chamados do dia a dia
cenario:     ## abre um chamado do dia a dia (make cenario c=j1); c=0 desfaz os abertos
	@test -n "$(c)" || (echo "uso: make cenario c=j1   (c=0 desfaz os abertos; a lista: make cenarios)" && exit 1)
	@bash scripts/cenario.sh abrir "$(c)"

dica:        ## a proxima dica de um chamado (make dica c=j1)
	@test -n "$(c)" || (echo "uso: make dica c=j1" && exit 1)
	@bash scripts/cenario.sh dica "$(c)"

cenarios:    ## os chamados do dia a dia: abertos, resolvidos e as dicas vistas
	@bash scripts/cenario.sh listar

testar-cenarios: ## (manutencao) abre, reprova e desfaz cada chamado; s=PASTA testa tambem as solucoes
	@bash scripts/testar_cenarios.sh $(s)

# ---- atualizar: recusa com chamado aberto (.cenarios/<c>.aberto) ----
# Sobrescreve o alvo do liga.mk, que procura o estado em .cenarios.json; aqui o
# estado dos chamados fica em .cenarios/ (um arquivo <c>.aberto por chamado,
# escrito por scripts/cenario.sh). O liga.mk e copia fiel e nao pode ser editado.
atualizar:   ## troca para a versao nova do liga.versao (recusa com chamado aberto)
	@if ls .cenarios/*.aberto >/dev/null 2>&1; then \
	  echo "  Feche ou desfaca os chamados abertos antes de atualizar."; exit 1; \
	fi
	@printf 'FAMILIA=%s\nMOMENTO=%s\n' '$(FAMILIA_DECL)' '$(MOMENTO_DECL)' > .liga.lock
	@echo "  Versao fixada: familia $(FAMILIA_DECL), momento $(MOMENTO_DECL)."
	@FAMILIA='$(FAMILIA_DECL)' MOMENTO='$(MOMENTO_DECL)' $(DC) pull
	@$(MAKE) --no-print-directory restaurar-momento SIM=1

# -------------------------------------------------------- provas (publico/privado)
# Contrato comum da familia 2027.1 (ver comum/README.md):
#   testar-sem-solucao  = as etapas que contam reprovam sem nada feito +
#                         a trilha de referencia aplicada (o gabarito PUBLICO das
#                         etapas, que os chamados exigem so para abrir) e sobre
#                         ela os chamados reprovam sem solucao + testar-docs.
#   testar-com-solucao  = a trilha inteira passa + as solucoes privadas aprovam
#                         (e as erradas reprovam). So o repositorio privado usa.
# Nenhum dos dois imprime solucao, gabarito ou saida de consulta.
# Guarda: as provas abaixo mexem no que e do aluno (chamados/, .cenarios/, tabelas
# dos bancos). So rodam com CI=true (o GitHub ja define) ou SIM=1; sem isso o
# scripts/guarda_prova.sh explica e sai com erro sem apagar nada.
guarda-prova:
	@SIM='$(SIM)' bash scripts/guarda_prova.sh

# A pasta das solucoes tem de existir: antes, uma pasta errada saia 0 sem testar nada.
solucoes-existem:
	@test -n "$(SOLUCOES)" || { echo "uso: make testar-com-solucao SOLUCOES=<pasta das solucoes>"; exit 1; }
	@test -d "$(SOLUCOES)" || { echo "  A pasta de soluções não existe: $(SOLUCOES)"; echo "  Use: make testar-com-solucao SOLUCOES=<pasta das solucoes>"; exit 1; }

testar-docs: ## (manutencao) sentinela da familia + coerencia da documentacao (sem banco)
	@python3 checar_familia.py
	@python3 tests/conferir_docs.py
	@bash scripts/testar_guardas.sh
	@python3 tests/conferir_plano_b.py
	@$(MAKE) --no-print-directory conferir-videos

testar-sem-solucao: guarda-prova subir ## (prova publica) etapas reprovam sem nada feito + chamados sem solucao + docs
	@bash scripts/esperar.sh tudo
	@python3 tests/seguir_trilha.py --so-reprova
	@python3 tests/seguir_trilha.py
	@bash scripts/testar_cenarios.sh
	@$(MAKE) --no-print-directory testar-docs

testar-com-solucao: guarda-prova solucoes-existem subir ## (prova privada) a trilha inteira passa e as solucoes aprovam (SOLUCOES=<pasta>)
	@bash scripts/esperar.sh tudo
	@python3 tests/seguir_trilha.py
	@bash scripts/testar_cenarios.sh "$(SOLUCOES)"
