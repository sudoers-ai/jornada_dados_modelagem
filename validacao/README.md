# 9️⃣ Regras de validação em SQL

> ⬅️ Anterior: [8. Dashboards](../dashboard/README.md) · [README principal](../README.md) · Etapa 9 de 10

Até aqui, quem conferiu os seus dados foi o repositório: o `make validar` roda
dezenas de verificações e diz se tudo está coerente. Nesta etapa a mão troca
de lado. **Você** escreve as regras de validação, em SQL, sobre os dados do
transacional — e revisa uma consulta que uma IA sugeriu para isso.

Saber escrever essas regras é o que separa um dado em que se confia de um dado
em que se torce para dar certo.

---

> Os vídeos desta etapa mostram o ambiente **antigo** do `liga_sudoers` (6 tabelas, ETL no Apache Hop): são o ponto de partida desta disciplina, não o passo a passo desta etapa.

<!-- videos:inicio -->
## 🎬 Vídeos desta etapa

- [Contrato de Dados  Evite Problemas e Colabore Melhor](https://www.youtube.com/shorts/34VocKcma38) — corte rápido
- [Aula 01 - Qualidade em Dados](https://www.youtube.com/watch?v=FdxxQfWHMeQ)
- [Texto para SQL usando Inteligência Artificial (LLM)](https://www.youtube.com/watch?v=fPJu9pHw4P8)
<!-- videos:fim -->

---

## O que é uma regra de validação

É uma pergunta com resposta conhecida. "Todo pedido tem pagamento?" A resposta
certa é **sim** — ou seja, o número de pedidos com pagamento tem que ser igual
ao número de pedidos. Quando os dois números batem, a regra passou. Quando não
batem, há um problema escondido nos dados.

Nesta etapa você vai montar uma **folha de validação**: uma view
`validacao.regras` com quatro regras, cada uma numa linha, com quatro colunas:

| coluna | o que é |
|---|---|
| `regra` | o nome da regra, em texto |
| `esperado` | o número que a regra deveria dar |
| `encontrado` | o número que os dados dão de verdade |
| `ok` | `true` quando `encontrado = esperado` |

As quatro regras:

1. **todo pedido tem pagamento** — `esperado` = total de pedidos; `encontrado` = pedidos com pagamento.
2. **todo pedido tem endereço de entrega** — `esperado` = total de pedidos; `encontrado` = pedidos com endereço preenchido.
3. **o valor de cada pedido é a soma dos itens** — `esperado` = `0` (nenhum pedido fora da regra); `encontrado` = quantos pedidos estão fora.
4. **toda pessoa tem exatamente um endereço principal** — `esperado` = total de pessoas; `encontrado` = pessoas com exatamente um endereço principal.

Se os dados estão sãos, as quatro regras passam: `ok` é `true` nas quatro.

---

## A consulta sugerida pela IA (com um defeito)

Pedimos a uma IA a consulta que cria essa view, e ela entregou o arquivo
[`validacao/regras.sql`](./regras.sql). Mas **uma das quatro regras está
errada**: o `encontrado` dela não reflete a realidade, então a regra parece
reprovar mesmo com os dados corretos.

O seu trabalho é o de quem revisa código de IA no dia a dia: **ler, achar o
erro e corrigir**. Não é reescrever tudo — três regras estão certas. É achar a
que mente.

> 💡 Dica de revisão: quando uma consulta junta (`JOIN`) uma tabela de "pai"
> com uma de "filho" e depois **conta**, ela conta os filhos, não os pais. Um
> pedido tem vários itens. Olhe a regra que compara pedido com item.

---

## Como trabalhar nesta etapa

Esta etapa usa só o banco transacional, já evoluído e com o histórico
carregado (etapas 3 e 4). Se você seguiu a trilha, já está tudo pronto.

**1. Leia a consulta sugerida.** Abra o arquivo e entenda cada regra antes de
rodar:

```bash
cat validacao/regras.sql
```

**2. Rode a sugestão como veio, para ver o defeito aparecer:**

<!-- rodar: shell falha-esperada -->
```bash
make sql-oltp f=validacao/regras.sql
make conferir e=9
```

A conferência refaz cada conta na hora, a partir das tabelas, e compara com a
sua view. Com o defeito, ela aponta a regra errada, assim:

```
❌ regra "o valor de cada pedido é a soma dos itens": a view diz esperado=0, encontrado=13979; o certo é esperado=0, encontrado=0 (revise validacao/regras.sql)
```

> A conta é feita **na hora**: o histórico muda com o dia da carga, então o
> número que aparece no seu ambiente pode ser outro. O que importa é que a sua
> view bata com o que a conferência recalcula.

**3. Corrija a regra errada** no `validacao/regras.sql`, salve, e rode de novo
os dois comandos acima.

**4. Confira:** quando as quatro regras passam, a conferência termina com:

```
✅ Etapa 9 conferida.
```

---

## 🆘 Se algo deu errado

| O que apareceu | O que fazer |
|---|---|
| `a view validacao.regras ainda não existe` | Rode `make sql-oltp f=validacao/regras.sql` (a sugestão precisa ser aplicada, nem que ainda com o defeito) |
| `a modelagem do transacional ainda tem pendências` | Falta a etapa 3: `make conferir e=3` |
| `o transacional ainda não tem pedidos` | Falta a etapa 4: `make historico` |
| `a view diz esperado=..., encontrado=...` | A regra apontada está errada; compare a conta dela com o que a regra deveria medir |
| Quero voltar à sugestão original da IA | `git checkout validacao/regras.sql` |

Mais em [docs/faq.md](../docs/faq.md).

---

## ✅ Antes de seguir

* [ ] Li a consulta sugerida e entendi as quatro regras
* [ ] Vi a conferência apontar a regra com defeito
* [ ] Corrigi a regra errada (e só ela) no `validacao/regras.sql`
* [ ] `make conferir e=9` termina com **✅ Etapa 9 conferida**
* [ ] Sei dizer por que o defeito contava itens no lugar de pedidos

Você fechou a trilha guiada: dos dados até a prova de que eles são confiáveis.

---

# ➡️ Continue em [desafios/desafios.md](../desafios/desafios.md)
