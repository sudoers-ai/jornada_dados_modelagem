# 📐 Liga Sudoers — Modelagem de Dados

> 🗺️ **Na Jornada, este curso é «O faturamento que não bate».** Você dá forma aos dados para que cada relatório conte a mesma verdade, do pedido à diretoria.
> Veja onde ele fica no [Mapa da Jornada](https://sudoers-ai.github.io/#/mapa/jornada_dados_modelagem) e [como a Jornada funciona](https://sudoers-ai.github.io/#/como).

![Desafio Engenheiro de Dados](Desafio%20-%20Jornada%20Engenharia%20de%20Dados.png "Desafio Engenheiro de Dados")

> Parte 3 da **Jornada Engenharia de Dados**. Nas outras partes você move o
> dado ([`jornada_dados`](https://github.com/sudoers-ai/jornada_dados)) e
> escolhe onde ele mora ([`jornada_dados_nosql`](https://github.com/sudoers-ai/jornada_dados_nosql)).
> Aqui você dá **forma** a ele.
>
> Este repositório é **autocontido**: não depende de nenhum outro para ser
> concluído. Você só precisa de Docker.

Bem-vindo ao Mapa do Engenheiro de Dados, módulo **Data Modeling**. Este é um
laboratório 100% prático: você recebe uma empresa funcionando, com um banco
transacional, um Data Warehouse e dashboards — e três demandas da diretoria
que a modelagem atual **não consegue responder**.

O seu trabalho é evoluir a modelagem, dos dois lados, até responder.

---

## 🎯 O que você vai aprender

Não é "como escrever `CREATE TABLE`". É **por que a mesma informação precisa
de dois desenhos diferentes**.

| No banco transacional (OLTP) | No banco dimensional (DW) |
|---|---|
| O objetivo é **gravar** sem errar | O objetivo é **responder** sem pensar em `JOIN` |
| 3ª forma normal: cada fato num lugar só | Star schema: fatos no centro, dimensões em volta |
| Guarda como as coisas **estão** | Guarda como as coisas **eram** em cada momento |
| Muitas tabelas pequenas | Poucas tabelas largas |

Ao final você terá feito, com as próprias mãos:

* a evolução de um modelo transacional em produção (colunas novas, tabelas
  novas, chaves estrangeiras, relacionamento N:N, triggers);
* a conversão desse modelo para o dimensional — entendendo que **o dado não é
  copiado, é transformado**;
* os três tipos de tabela fato (transacional, snapshot periódico e snapshot
  acumulado) e os dois tipos mais usados de dimensão (SCD tipo 1 e tipo 2);
* um ETL em SQL puro, passo a passo;
* dashboards que respondem às três demandas.

---

## 📨 As três demandas

A Liga Sudoers é um e-commerce que só entrega em **SP, MG e RJ**. A diretoria
chegou com três pedidos:

| # | Quem pediu | O pedido |
|---|---|---|
| 1 | **Antifraude** | "Clientes reclamam de compras que não fizeram. Quero saber onde, por qual aparelho e por qual motivo a fraude acontece." |
| 2 | **Logística** | "Pagamos o frete por peso. Quero o histórico diário do peso transportado e saber qual transportadora atrasa." |
| 3 | **Operações** | "Não sei onde o pedido trava. Quero ver o ciclo inteiro: criado, pago, separado, enviado, entregue." |

A modelagem de hoje não tem onde guardar nenhuma dessas respostas. É por aí
que a disciplina começa.

---

## 🧭 Como a disciplina funciona

```
   VOCÊ MODELA                    O SCRIPT CONFERE                VOCÊ VÊ
┌─────────────────┐            ┌─────────────────────┐        ┌──────────────┐
│ lê a demanda    │            │ make historico      │        │              │
│ abre o modelo   │ ─────────► │ make streaming      │ ─────► │  dashboards  │
│ (DBML)          │            │ make etl            │        │  no Metabase │
│ aplica no banco │            │                     │        │              │
└─────────────────┘            │ rodou = está certo  │        └──────────────┘
                               │ parou = diz o que   │
                               │         falta       │
                               └─────────────────────┘
```

1. **O modelo já está desenhado.** Ele está em [`modelagem/dbml/`](./modelagem/dbml/),
   no formato do [dbdiagram.io](https://dbdiagram.io). Você não precisa
   inventar a modelagem: precisa **entendê-la** e **replicá-la no banco**.
2. **O passo a passo te leva pela mão.** Cada etapa explica o motivo de cada
   tabela e de cada coluna antes de mostrar o comando.
3. **Os scripts são a prova.** O gerador de histórico, o streaming e o ETL
   conferem o seu banco contra o modelo antes de rodar. Se você fez certo,
   eles rodam até o fim. Se não, eles param e dizem exatamente o que falta:

```
❌ Modelagem do TRANSACIONAL (OLTP) incompleta. Corrija antes de continuar:

   produtos.peso_gramas         a coluna não existe
   transportes                  a tabela não existe
   carga_pedidos                falta a chave estrangeira (FK) para pedidos(id)
```

4. 🧭 **Travou?** Não há gabarito para baixar: os tokens de conhecimento vêm do que você mesmo resolve. Leia o «Se algo deu errado» da etapa, rode `make conferir e=N` para ver o que falta e peça ajuda na **Recepção** da Liga (o grupo em que você entra pelo link que o Cogno te envia no privado ao entrar na Liga): cole essa saída e marque o Oráculo. Os colegas ajudam, e o Cogno responde com uma dica enigmática, nunca com a resposta pronta.

---

## ✅ Pré-requisitos

* [ ] **Docker** e **Docker Compose v2** (o comando é `docker compose`, com espaço)
* [ ] **`make`** — todos os comandos da trilha começam com ele
* [ ] ~4 GB de RAM livres e ~5 GB de disco para as imagens

> **Você não precisa instalar Python, PostgreSQL nem biblioteca nenhuma.**
> Tudo roda dentro de containers.

### 🪟 Estou no Windows

Siga primeiro o guia **[Preparando o Windows](./docs/windows.md)**. Ele
instala o WSL2, o Docker Desktop e o `make`, e baixa o repositório no lugar
certo. Leva uns 20 minutos, uma vez só.

> ⚠️ No Windows, **todos os comandos da trilha são digitados no terminal do
> Ubuntu (WSL)**, nunca no PowerShell.

Ao terminar o guia, volte para cá e continue do passo
[3. Confira o terreno](#3-confira-o-terreno).

### 🐧 Estou no Linux ou no Mac

Além do Docker, falta só o `make`, que não vem com o Docker e na maioria das
máquinas não vem instalado:

| Sistema | Como instalar |
|---|---|
| Ubuntu / Debian | `sudo apt update && sudo apt install make` |
| Fedora | `sudo dnf install make` |
| Mac | `xcode-select --install` |

No Mac, dê pelo menos 4 GB de memória ao Docker Desktop (Settings →
Resources).

---

## ▶️ Começando em 5 minutos

### 1. Baixe o repositório

Digite uma linha de cada vez:

```bash
mkdir -p ~/jornada
cd ~/jornada
git clone https://github.com/sudoers-ai/jornada_dados_modelagem.git
cd jornada_dados_modelagem
```

É a mesma pasta do botão **Instalar**, então a Jornada reconhece a cópia. Se ela já estiver aberta, recarregue a página.

(No Windows você já fez isso no [guia de preparação](./docs/windows.md), dentro
do terminal do Ubuntu.)

### 2. Confira se você tem o `make`

<!-- rodar: shell -->
```bash
make --version
```

Tem que aparecer a versão, em algo como:

```text
GNU Make 4.3
```

Se aparecer `make: command not found` (ou `comando não encontrado`):

* **no Windows**, você provavelmente está no PowerShell. Abra o terminal do
  **Ubuntu** e veja o [guia de preparação](./docs/windows.md);
* **no Linux ou no Mac**, instale com o comando da tabela
  [logo acima](#-estou-no-linux-ou-no-mac) e repita este passo.

### 3. Confira o terreno

<!-- rodar: shell -->
```bash
make verificar
```

Ele checa Docker, Compose, portas e memória, e diz em português o que fazer se
algo estiver errado. Saída esperada:

```
Conferindo o ambiente

  ✅ Docker respondendo (29.9.0)
  ✅ Docker Compose v2 (5.6.0)
  ✅ porta 5440 livre (PostgreSQL transacional)
  ✅ porta 5441 livre (PostgreSQL dimensional)
  ✅ porta 3020 livre (Metabase)
  ✅ memória disponível para o Docker: 31 GB

Tudo certo. Próximo passo: make subir
```

> Se alguma porta estiver ocupada, a mensagem diz qual linha do arquivo `.env`
> trocar. Não precisa mexer em mais nada.

### 4. Instale e suba o ambiente

Você vai precisar do Docker aberto. Só isso.

<!-- rodar: shell -->
```bash
make instalar
```

O `make instalar` baixa as ferramentas prontas da Jornada (as imagens da
família 2027.1 e os dados da Liga). Só na primeira vez — depois ficam guardadas
no seu computador.

<!-- rodar: shell -->
```bash
make subir
```

O `make subir` liga os bancos e o Metabase e deixa tudo pronto com os dados da
Liga. Na primeira vez leva alguns minutos. Você verá o Docker criando a rede,
os volumes e os containers, e no fim:

```
...
  ✅ modelagem_metabase pronto

  Tudo no ar.
  Primeira vez? Continue em modelagem/01_legado/README.md
  Voltando?     make status mostra onde voce parou
```

O Metabase é o último a ficar pronto (de 15 segundos a 2 minutos, conforme a
máquina). O comando espera por ele.

> **Dica:** se um dia aparecer «há versão nova», é porque a Jornada melhorou as
> ferramentas. Enquanto você estiver no meio de um desafio, nada muda. Quando
> quiser atualizar, feche os desafios abertos e rode `make atualizar`. Ele
> recarrega o banco transacional sem perguntar: o que você fez nele é apagado.

### Já tinha este curso de antes? Leia antes de atualizar

O banco interno do Metabase passou do PostgreSQL 14 para o 16, e o volume antigo
não abre nele. Por isso o ambiente sobe com um Metabase novo, com os dashboards do
curso, e as perguntas, os dashboards e os consertos nos painéis que você fez antes
não aparecem nele.

Antes de atualizar, copie o SQL das suas perguntas: abra cada uma no Metabase e
salve o texto num arquivo na pasta do curso.

Atualize com `git pull` (no app da Jornada, **Atualizar (git pull)**), e não com
`make atualizar`, que apaga o transacional. Depois, rode `make subir`.

O transacional e o dimensional continuam os mesmos, com o que você fez neles, e os
seus arquivos também. O volume antigo do Metabase fica sem uso até você rodar
`make limpar`, que apaga tudo, inclusive ele.

Já baixou em outra pasta e ainda não clicou em **Instalar**? No terminal, crie a pasta com `mkdir -p ~/jornada`, mova o curso com `mv ~/jornada_dados_modelagem ~/jornada/` (se você baixou em outro lugar, troque `~/jornada_dados_modelagem` por ele) e recarregue a página. Se já clicou, peça ajuda na Recepção da Liga antes de mover.

### 5. Confira que subiu

<!-- rodar: shell -->
```bash
make status
```

```
  serviços  4 de 4 prontos
   ● postgres_oltp   ● postgres_dw   ● metabase_db   ● metabase

  0 ambiente      ✅ transacional responde   ✅ dimensional responde   ✅ Metabase responde
  1 legado        exploração: não deixa rastro (confira pelo fim do roteiro)
  2 demandas      leitura: não deixa rastro (confira pelo fim do roteiro)
  3 transacional  ⬜ modelagem igual ao modelo (15 pendências)
  4 histórico     ⬜ histórico   ⬜ streaming
  5 DW de hoje    ⬜ ETL antigo carregou o DW   ⬜ produto duplicado (Problema 2)
  6 dimensional   ⬜ modelagem igual ao modelo (31 pendências)
  7 ETL novo      ⬜ ponte   ⬜ staging   ⬜ 7 dimensões   ⬜ 4 fatos
  8 dashboards    ⬜ Metabase sincronizado   ⬜ antigos consertados   ⬜ Antifraude   ⬜ Logística   ⬜ Ciclo do pedido
  9 validação     ⬜ a consulta sugerida ainda não foi revisada

  ➡️  Você está no começo da trilha. As etapas 1 e 2 são de leitura e não deixam rastro:
     se ainda não fez, comece por modelagem/01_legado/README.md
     se já fez, a próxima é a etapa 3 - Evoluir o transacional: modelagem/03_evolucao_oltp/README.md
  O detalhe de uma etapa, item por item: make conferir e=3   (de 0 a 9)
```

Leia assim:

* **serviços** — tem que dizer `4 de 4 prontos`, com as quatro bolinhas
  verdes. Bolinha amarela é serviço ainda iniciando (o Metabase demora):
  espere um minuto e rode de novo. Vermelha é serviço parado: veja o
  [❓ FAQ](./docs/faq.md).
* **as linhas numeradas** são as etapas da trilha. ✅ é o que já está feito e
  ⬜ o que ainda falta. Agora está quase tudo em ⬜: você ainda não começou.
* **a linha com ➡️** diz qual é a próxima etapa e qual roteiro abrir.

Guarde este comando: é com ele que você começa toda aula.

### 6. Confira a etapa

Toda etapa da trilha termina do mesmo jeito: com `make conferir e=N`, em que
`N` é o número da etapa. Ele confere, item por item, se a etapa está
completa. A preparação do ambiente é a etapa 0:

<!-- rodar: shell -->
```bash
make conferir e=0
```

```
Conferindo a etapa 0 - Ambiente (README.md)

  ✅ os 4 serviços estão prontos (healthy): postgres_oltp, postgres_dw, metabase_db, metabase
  ✅ PostgreSQL transacional (OLTP) responde, com o cadastro carregado: 12 categorias, 200 produtos, 500 pessoas
  ✅ PostgreSQL dimensional (DW) responde, com as tabelas dim_pessoas, dim_produtos e fato_pedidos
  ✅ Metabase responde e aceita o usuário padrão (contato@sudoers.com.br)

✅ Etapa 0 conferida. Roteiro seguinte: modelagem/01_legado/README.md
```

Quatro ✅ e a frase **Etapa 0 conferida**: o ambiente está pronto. Se aparecer
um ❌, o texto entre parênteses diz o que fazer.

---

## 🚪 O que subiu

| Serviço | Container | Endereço | Credenciais |
|---|---|---|---|
| PostgreSQL **transacional** (OLTP) | `modelagem_oltp` | `localhost:5440`, banco `liga_sudoers` | `sudoers` / `password` |
| PostgreSQL **dimensional** (DW) | `modelagem_dw` | `localhost:5441`, banco `liga_sudoers_dw` | `sudoers` / `password` |
| **Metabase** (dashboards) | `modelagem_metabase` | http://localhost:3020 | `contato@sudoers.com.br` / `*liga01` |

Para entrar nos bancos você não precisa de cliente instalado:

```bash
make psql-oltp     # abre o psql no transacional
make psql-dw       # abre o psql no dimensional
```

Dentro do `psql`, `\dt` lista as tabelas, `\d nome_da_tabela` descreve uma
tabela e `\q` sai.

> As portas fogem do padrão de propósito: assim este repositório convive com
> `liga_sudoers`, `jornada_dados` e `jornada_dados_nosql`, se você os tiver
> rodando.

---

## 🗺️ A trilha

Cada etapa é uma pasta com o seu próprio README. **Siga na ordem** — cada uma
termina dizendo para onde ir.

| # | Etapa | O que você faz | A prova de que deu certo | Conta para a disciplina? |
|---|---|---|---|---|
| 1 | [Conhecer o legado](./modelagem/01_legado/README.md) | Explora as 6 tabelas, o DW e os dashboards que existem hoje | Você sabe dizer o que o modelo atual **não** responde | leitura |
| 2 | [As três demandas](./modelagem/02_demandas/README.md) | Lê os pedidos da diretoria e o modelo que os atende | Você sabe explicar cada tabela nova | leitura |
| 3 | [Evoluir o transacional](./modelagem/03_evolucao_oltp/README.md) | Cria 7 tabelas e 8 colunas no OLTP | `make conferir-oltp` sem pendências | ✅ conta |
| 4 | [Histórico e streaming](./data_simulator/README.md) | Roda os geradores de dados | `make historico` e `make streaming` rodam até o fim | ✅ conta |
| 5 | [O DW de hoje](./modelagem/04_dw_legado/README.md) | Roda o ETL antigo e descobre onde ele mente | Você encontra o faturamento contado em dobro | extra (opcional) |
| 6 | [Evoluir o dimensional](./modelagem/05_evolucao_dw/README.md) | Recria o star schema: 7 dimensões e 4 fatos | `make conferir-dw` sem pendências | ✅ conta |
| 7 | [O ETL novo](./etl/README.md) | Transforma o transacional em dimensional, passo a passo | `make etl` e `make validar` sem falhas | ✅ conta |
| 8 | [Dashboards](./dashboard/README.md) | Conserta os painéis antigos e cria os novos | `make conferir-dashboards` sem pendências | extra (opcional) |
| 9 | [Regras de validação em SQL](./validacao/README.md) | Escreve regras de validação em SQL e revisa uma consulta sugerida por IA | `make conferir e=9` sem itens a corrigir | ✅ conta |
| 10 | [Desafios](./desafios/desafios.md) | Júnior, Pleno e Sênior | Os seus entregáveis | entregáveis |

> **O que conta para a disciplina:** as etapas marcadas **✅ conta** (3, 4, 6,
> 7 e 9) são o núcleo e cabem nas 8 horas de prática. As **extras** (5 e 8)
> continuam na trilha e são **opcionais**: aprofundam o assunto quando sobra
> tempo, mas não são exigidas. As etapas 1 e 2 são de leitura e a 10 são os
> seus entregáveis.

Tempo estimado: 6 a 8 horas, que podem ser divididas em várias aulas. O
ambiente guarda o seu progresso entre uma aula e outra.

Toda etapa termina com o mesmo comando, `make conferir e=N` (o `N` é o número
da etapa na tabela acima), e `make status` mostra a qualquer momento onde
você está. Os dois estão explicados logo abaixo.

---

## 🧭 Onde eu parei? Fiz certo?

Dois comandos acompanham você pela trilha inteira. Eles olham o **estado** do
ambiente (as tabelas, as linhas, os dashboards), e não o que você digitou. E
só **leem**: nada é alterado, então pode rodar quantas vezes quiser.

```bash
make status          # onde eu parei?  os serviços e o resumo de cada etapa
make conferir e=4    # fiz certo?      uma etapa (aqui, a 4), item por item
```

### `make status` — onde eu parei?

É o comando do começo de cada aula. Este é o de quem terminou a etapa 5:

```
  serviços  4 de 4 prontos
   ● postgres_oltp   ● postgres_dw   ● metabase_db   ● metabase

  0 ambiente      ✅ transacional responde   ✅ dimensional responde   ✅ Metabase responde
  1 legado        exploração: não deixa rastro (confira pelo fim do roteiro)
  2 demandas      leitura: não deixa rastro (confira pelo fim do roteiro)
  3 transacional  ✅ modelagem igual ao modelo (13 tabelas)
  4 histórico     ✅ histórico (5002 pedidos)   ✅ streaming
  5 DW de hoje    ✅ ETL antigo carregou o DW   ✅ produto duplicado (Problema 2)
  6 dimensional   ⬜ modelagem igual ao modelo (31 pendências)
  7 ETL novo      ⬜ ponte   ⬜ staging   ⬜ 7 dimensões   ⬜ 4 fatos
  8 dashboards    ⬜ Metabase sincronizado   ⬜ antigos consertados   ⬜ Antifraude   ⬜ Logística   ⬜ Ciclo do pedido
  9 validação     ⬜ a consulta sugerida ainda não foi revisada

  ➡️  Continue na etapa 6 - Evoluir o dimensional: modelagem/05_evolucao_dw/README.md
  O detalhe de uma etapa, item por item: make conferir e=6   (de 0 a 9)
```

✅ é o que já está feito, ⬜ o que falta, e a linha com ➡️ diz qual roteiro
abrir. As etapas 1 e 2 são de leitura: não mudam nada no ambiente, então não
têm ✅ nem ⬜.

### `make conferir e=N` — fiz certo?

É o comando do **fim** de cada etapa (o roteiro lembra você). Ele mostra um
item por linha:

| Símbolo | Quer dizer | O que fazer |
|---|---|---|
| ✅ | Está feito e está certo | Nada |
| ❌ | Falta fazer, ou ficou diferente do esperado | O texto entre parênteses diz qual seção do roteiro resolve. Corrija e confira de novo |
| ⚠️ | Um lembrete (um passo opcional, um dado que ainda não chegou) | Leia; não impede de seguir |

Por exemplo, quem chega à etapa 4 e ainda não gerou o histórico vê:

```
Conferindo a etapa 4 - Histórico e streaming (data_simulator/README.md)

  ❌ o transacional ainda não tem pedidos (4.1 O histórico: make historico)

1 item a corrigir. O texto entre parênteses diz como resolver. Roteiro desta etapa: data_simulator/README.md

make: *** [Makefile:61: conferir] Error 1
```

O ❌ diz o que falta (`o transacional ainda não tem pedidos`) e onde está a
solução (seção `4.1 O histórico` do roteiro, comando `make historico`).

> A última linha, `make: *** [...] Error 1`, aparece sempre que há um ❌. Não é
> um erro novo: é só o `make` avisando que a conferência não passou.

O que cada conferência olha:

| Comando | Roteiro | O que é conferido |
|---|---|---|
| `make conferir e=0` | este README | os 4 serviços prontos, os dois bancos e o Metabase respondendo |
| `make conferir e=1` | [Conhecer o legado](./modelagem/01_legado/README.md) | o ponto de partida está inteiro (a etapa é de exploração) |
| `make conferir e=2` | [As três demandas](./modelagem/02_demandas/README.md) | nada: a etapa é de leitura |
| `make conferir e=3` | [Evoluir o transacional](./modelagem/03_evolucao_oltp/README.md) | o transacional igual ao modelo: tabelas, colunas, chaves e triggers |
| `make conferir e=4` | [Histórico e streaming](./data_simulator/README.md) | o histórico carregado, os dados coerentes, o streaming rodado |
| `make conferir e=5` | [O DW de hoje](./modelagem/04_dw_legado/README.md) | o DW antigo carregado e o produto duplicado (só até começar a etapa 6) |
| `make conferir e=6` | [Evoluir o dimensional](./modelagem/05_evolucao_dw/README.md) | o dimensional igual ao modelo |
| `make conferir e=7` | [O ETL novo](./etl/README.md) | a ponte, a staging, as 7 dimensões e os 4 fatos com linhas, e o DW fechando com o transacional |
| `make conferir e=8` | [Dashboards](./dashboard/README.md) | todos os gráficos rodando, os antigos consertados e os 3 dashboards novos |
| `make conferir e=9` | [Regras de validação em SQL](./validacao/README.md) | as quatro regras de validação batendo com a conta feita na hora |

### Voltando para a aula seguinte

1. Na pasta do repositório, suba o ambiente: `make subir`. Os seus dados
   continuam onde você deixou.
2. Rode `make status` e leia a linha com ➡️.
3. Abra o roteiro que ela indica e continue de onde parou. Na dúvida sobre o
   que já fez dentro da etapa, `make conferir e=N` mostra item por item.
4. Ao terminar a etapa, rode o `make conferir e=N` dela.
5. Ao fim da aula, `make derruba` para os containers e **mantém** o seu
   progresso.

---

## 🚨 Chamados do dia a dia

Depois da trilha, vem o trabalho de verdade: alguém da empresa abre um chamado, e o
problema aparece **no seu ambiente**. São 9 chamados em três níveis: 🟢 Júnior
(`j1` a `j3`), 🟡 Pleno (`p1` a `p3`) e 🔴 Sênior (`s1` a `s3`). Os do
Júnior pedem a etapa 3 feita (o transacional evoluído e o `make historico`); os do Pleno e
os do Sênior, a trilha até a etapa 7 (o DW novo, carregado pelo `make etl`).

| Comando | O que faz |
|---|---|
| `make cenarios` | lista os chamados: abertos, resolvidos e as dicas vistas |
| `make cenario c=j1` | abre o chamado `j1`: cria o problema e mostra o pedido |
| `make dica c=j1` | a próxima dica (são 3: onde olhar, o que está errado, como resolver) |
| `make conferir c=j1` | resolveu? sem estragar o resto? |
| `make cenario c=0` | desfaz os chamados abertos (os seus arquivos ficam) |

Cada chamado traz o arquivo `chamados/j1.sql`: você corrige e roda com
`make sql-oltp f=chamados/j1.sql`. No Júnior, o problema está sempre na consulta ou numa
regra que falta: mexer nos dados não resolve, e o `make conferir` percebe.

No Pleno (cerca de 2 h cada), a causa fica escondida: o chamado conta o sintoma, e você
investiga nos dois bancos (`make psql-oltp` e `make psql-dw`) até achar. O conserto
pode pedir o arquivo do chamado, um índice, uma tabela nova no DW ou um reparo nos dados,
sempre sem estragar o resto: o `make conferir` confere também o que estava certo.

No Sênior (cerca de 3 h cada), o chamado mistura investigação com uma decisão de projeto:
o conserto pode estar no ETL (`etl/sql/`) ou numa carga do chamado (`chamados/s2.sql`, no DW,
com `make sql-dw f=...`), e o modelo do DW continua o do contrato. A conferência testa também
o próximo caso (um registro ruim novo, um reajuste novo, um pedido novo), e desfaz o teste no fim.

> Quem é da Liga Sudoers (Os escolhidos) abre os chamados pela **Jornada**, na tela
> **Meu trabalho**. Lá o chamado tem relógio, cada dica mostra o preço antes de abrir e
> cada chamado resolvido vale tokens de conhecimento da Liga.

Para quem mantém o repositório: [como os chamados são feitos](./cenarios/README.md).

---

<!-- videos:inicio apoio -->
## 🎬 Cortes de apoio

Cortes rápidos sobre modelagem, qualidade e relatórios.

**Contrato e qualidade de dados**

- [Contrato de Dados  Evite Problemas e Colabore Melhor](https://www.youtube.com/shorts/34VocKcma38)

**Relatórios e dashboards com propósito**

- [A VERDADE sobre Visualizações e Modelos de Dados!](https://www.youtube.com/shorts/ewjuzvpufPY)
- [A Verdade sobre Ciência de Dados e Relatórios!](https://www.youtube.com/shorts/KFOzX4FDQ5M)

**Streaming de dados**

- [Streaming de Dados](https://www.youtube.com/shorts/4Sd3pMO16Ak)

**Do transacional ao analítico**

- [A Revolução dos Dados  O Modelo Relacional de Edgar Francod](https://www.youtube.com/shorts/5RAxQiVBPfY)
<!-- videos:fim apoio -->

<!-- videos:inicio aprofundar -->
## Para aprofundar

A playlist [Data Modeling - Jornada Engenheiro de Dados](https://www.youtube.com/playlist?list=PLD3-a_5KsN3mBrcfHfB8i3erZf_9eqfw8) mostra, em vídeo, o caminho do transacional ao dashboard no ambiente **antigo** do [`liga_sudoers`](https://github.com/sudoers-ai/liga_sudoers). É o ponto de partida desta disciplina: assista para entender o antes, e use os roteiros para fazer o depois. Aulas que ainda não estão numa etapa gerada:

**Ambiente e ponto de partida**

- [Aula 03 -  Rodando Docker](https://www.youtube.com/watch?v=JjW6LEd0ExM)
- [Mapa Engenharia de Dados 01 - Roadmap de aprendizado](https://www.youtube.com/watch?v=5kRAXMmogT4)

**A História do Bit**

- [Capítulo 04 — A Forma do Conhecimento: Da Tábua de Argila ao Data Vault](https://www.youtube.com/watch?v=N4nfVag-UWY)
- [Capítulo 4 — A Forma do Conhecimento: Da Tábua de Argila ao Data Vault](https://medium.com/@aquino.vale/cap%C3%ADtulo-4-a-forma-do-conhecimento-da-t%C3%A1bua-de-argila-ao-data-vault-7ab29ea18c50) — artigo

**Dos dados brutos à análise**

- [Capítulo 05 — A Indústria da Transformação: Do Petróleo ao SQL](https://medium.com/@aquino.vale/cap%C3%ADtulo-05-a-ind%C3%BAstria-da-transforma%C3%A7%C3%A3o-do-petr%C3%B3leo-ao-sql-fce91374c7b0) — artigo
- [Transformando dados em informação](https://medium.com/@aquino.vale/transformando-dados-em-informa%C3%A7%C3%A3o-393c8cb8298d) — artigo
- [Capítulo 06 — A Era da Análise: Quando os Dados se Tornaram Território](https://medium.com/@aquino.vale/cap%C3%ADtulo-06-a-era-da-an%C3%A1lise-quando-os-dados-se-tornaram-territ%C3%B3rio-30b7c5f8585e) — artigo

**Por que modelar**

- [A importância da modelagem](https://medium.com/@aquino.vale/a-import%C3%A2ncia-da-modelagem-359a7df80d80) — artigo
- [Why a Data Mart?](https://medium.com/@aquino.vale/why-a-data-mart-9fc79c5e6d60) — artigo
<!-- videos:fim aprofundar -->

## 📺 Playlist

Para assistir em vídeo, a playlist [A História do Bit](https://www.youtube.com/playlist?list=PLN6BLxkzCZuM) (opcional).

Deixe seu like e comentário nos vídeos do YouTube, isso ajuda e incentiva nosso trabalho.

---

## 📚 Material de apoio

* [📐 Do transacional ao dimensional](./docs/modelagem.md) — o texto que explica o **porquê** de tudo
* [📖 Glossário](./docs/glossario.md) — grão, chave substituta, SCD, snapshot... em português claro
* [✅ Checklist do aluno](./docs/checklist.md) — para marcar o que já fez
* [🪟 Preparando o Windows](./docs/windows.md) — WSL2, Docker Desktop e `make`, passo a passo
* [🔎 Validação por evidências](./docs/validacao_evidencia.md) — como provar que cada etapa funcionou
* [❓ FAQ de aula](./docs/faq.md) — erros comuns e como resolver
* [⌨️ Comandos](./docs/comandos.md) — todo `make` e o `docker` equivalente
* [👩‍💻 Perfis e responsabilidades](./docs/perfis.md) — quem faz o quê num time de dados
* [🔗 Integração com os outros repositórios](./integracao/README.md) — **opcional**, para quem cursou as outras partes

---

## 🧰 Comandos do dia a dia

```bash
make ajuda          # lista todos os comandos
make status         # onde eu parei? os serviços e o resumo de cada etapa
make conferir e=3   # fiz certo? confere uma etapa (aqui, a 3), item por item
make validar        # o que está nos bancos está coerente?
make derruba        # para tudo, MANTENDO os dados (use ao fim da aula)
make subir          # volta de onde parou
make limpar         # para tudo e APAGA os dados (recomeça do zero)
make diagnostico    # relatório completo para mandar ao instrutor
```

---

## 🤝 Contribuição

Contribuições são bem-vindas! Abra uma *issue* ou envie um *pull request*.

## 📜 Licença

Este projeto está licenciado sob a **Licença SUDOERS**.

---

# ➡️ Comece em [modelagem/01_legado/README.md](./modelagem/01_legado/README.md)
