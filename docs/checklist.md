# ✅ Checklist do aluno

> ⬅️ [README principal](../README.md)

Use este checklist para não se perder entre as etapas. Marque cada item
**somente depois de ver a evidência** correspondente. O detalhe de cada
evidência está em [validacao_evidencia.md](./validacao_evidencia.md).

Dois comandos ajudam a preencher esta lista: `make status` mostra onde você
parou, e `make conferir e=N` confere a etapa `N`, item por item.

> **O que conta para a disciplina:** as etapas marcadas **✅ conta** (3, 4, 6,
> 7 e 9) são o núcleo e cabem nas 8 horas de prática. As marcadas **extra** (5
> e 8) continuam na trilha e são **opcionais**: aprofundam o assunto, mas não
> são exigidas.

### 0) Preparação do ambiente

* [ ] **Windows:** segui o guia [Preparando o Windows](./windows.md) e estou no terminal do Ubuntu (WSL)
* [ ] Docker e Docker Compose v2 instalados
* [ ] `make --version` mostra a versão do `make`
* [ ] `make verificar` terminou com **Tudo certo**
* [ ] `make subir` terminou com **Tudo no ar**
* [ ] `make status` mostra **4 de 4 prontos**
* [ ] `make conferir e=0`: **Etapa 0 conferida**

### 1) Conhecer o legado

* [ ] Listei as 6 tabelas do transacional (`\dt`)
* [ ] Contei 12 categorias, 200 produtos, 500 pessoas e 0 pedidos
* [ ] Listei as 6 tabelas do DW
* [ ] Entrei no Metabase e abri os dashboards **Transacional** e **Datawehoure**
* [ ] Sei dizer por que nenhuma das três demandas tem resposta hoje
* [ ] `make conferir e=1`: **Etapa 1 conferida**

### 2) As três demandas

* [ ] Abri o `02_oltp_evoluido.dbml` no dbdiagram.io
* [ ] Sei a diferença entre `dispositivo` e `device_id`
* [ ] Sei por que `enderecos` e `carga_pedidos` são tabelas
* [ ] Sei ler `pk`, `not null`, `default` e `Ref:` no modelo

### 3) Evoluir o transacional — ✅ conta para a disciplina

* [ ] Demanda 1 aplicada: `make conferir-oltp` caiu de 15 para 9 pendências
* [ ] Demanda 2 aplicada: caiu para 3
* [ ] Demanda 3 aplicada: **0 pendências**
* [ ] `\dt` lista 13 tabelas
* [ ] Vi a chave estrangeira recusar um `INSERT` inválido
* [ ] `make conferir e=3`: **Etapa 3 conferida**

### 4) Histórico e streaming — ✅ conta para a disciplina

* [ ] `make historico` terminou com **Histórico carregado com sucesso**
* [ ] Contagens conferidas: 5000 pedidos, 14976 itens, 590 transportes, 234 fraudes
* [ ] `make validar`: **25 passaram, 0 falharam**
* [ ] `make streaming ciclos=5` terminou com **Streaming concluído**
* [ ] Vi o pedido 1 por inteiro e os 6 anéis de fraude
* [ ] Anotei "Qtde vendas" e "Ticket médio" do dashboard Transacional
* [ ] `make conferir e=4`: **Etapa 4 conferida**

### 5) O DW de hoje — extra (opcional)

* [ ] `make etl-legado` carregou o DW antigo
* [ ] Vi o dashboard **Datawehoure** com dados
* [ ] Reproduzi o faturamento em dobro (quase 4× o real)
* [ ] Reproduzi a duplicação de vendas do produto 1
* [ ] Sei explicar o que é **grão**
* [ ] `make conferir e=5`: **Etapa 5 conferida** (rode **antes** de começar a etapa 6)

### 6) Evoluir o dimensional — ✅ conta para a disciplina

* [ ] Legado esvaziado (`TRUNCATE`) e `stg_*` removidas
* [ ] 7 dimensões criadas ou evoluídas: `make conferir-dw` caiu de 31 para 19
* [ ] 4 fatos criadas ou evoluídas: **0 pendências**
* [ ] Sei dizer o grão de cada uma das 4 fatos
* [ ] Sei por que o preço fica na fato
* [ ] `make conferir e=6`: **Etapa 6 conferida**

### 7) O ETL novo — ✅ conta para a disciplina

* [ ] Rodei os 13 passos (`make etl-passo p=00` até `p=12`) e li cada prova
* [ ] Vi o Ravi Rios com duas linhas em `dim_pessoas`
* [ ] Soma de `fato_pedidos` **igual** à soma dos pedidos do transacional
* [ ] Segunda rodada do `make etl`: `MERGE 0`
* [ ] Com o streaming ligado, o ETL atualizou só o que mudou
* [ ] `make validar`: **41 passaram, 0 falharam**
* [ ] `make conferir e=7`: **Etapa 7 conferida**

### 8) Dashboards — extra (opcional)

* [ ] `make metabase-sync` rodou
* [ ] Dashboard renomeado para **Data Warehouse**
* [ ] 4 gráficos do DW consertados (faturamento, ticket médio, regiões, churn)
* [ ] 3 gráficos do Transacional consertados (pedidos por data, produtos vendidos, valor por pedido)
* [ ] Gráfico novo "Pedidos por situação" no Transacional
* [ ] Dashboards **Antifraude**, **Logística** e **Ciclo do pedido** criados
* [ ] `make conferir-dashboards`: **Dashboards conferidos**
* [ ] `make conferir e=8`: **Etapa 8 conferida**

### 9) Regras de validação em SQL — ✅ conta para a disciplina

* [ ] Li a consulta sugerida por IA em `validacao/regras.sql` e entendi as quatro regras
* [ ] `make sql-oltp f=validacao/regras.sql` criou a view `validacao.regras`
* [ ] `make conferir e=9` apontou a regra com defeito
* [ ] Corrigi **só** a regra errada e salvei
* [ ] `make conferir e=9`: **Etapa 9 conferida**
* [ ] `make status` termina com **🏁 Trilha guiada concluída**

### 10) Desafios

* [ ] Escolhi o meu nível em [desafios/desafios.md](../desafios/desafios.md)
* [ ] Entregáveis prontos

### 11) Chamados do dia a dia

* [ ] `make cenarios` lista os chamados do Júnior, do Pleno e do Sênior
* [ ] `make conferir c=j1`: **Chamado j1 resolvido**
* [ ] `make conferir c=j2`: resolvido
* [ ] `make conferir c=j3`: resolvido
* [ ] `make conferir c=p1`: resolvido (depois da etapa 7)
* [ ] `make conferir c=p2`: resolvido
* [ ] `make conferir c=p3`: resolvido
* [ ] `make conferir c=s1`: resolvido (depois da etapa 7)
* [ ] `make conferir c=s2`: resolvido
* [ ] `make conferir c=s3`: resolvido

### Ao fim de cada aula

* [ ] `make derruba` (para os containers e **mantém** o seu progresso)
