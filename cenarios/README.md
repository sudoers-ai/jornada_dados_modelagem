# 🚨 Os chamados do dia a dia: como são feitos

> ⬅️ [README principal](../README.md)

Para quem mantém o repositório. O aluno usa só os comandos do README.

## Um chamado é uma pasta

| Arquivo | O que é |
|---|---|
| `chamado.md` | o pedido: `# Título`, `**De:** quem pediu`, o que é "resolvido" e o passo a passo |
| `dica1.md` a `dica3.md` | onde olhar, o que está errado, como resolver |
| `abrir.sh` | cria o problema; chama `recusa "…"` quando falta um pré-requisito |
| `desfazer.sh` | desfaz o que o `abrir.sh` fez (o `make cenario c=0` usa) |
| `conferir.sh` | chama `passou "…"` e `falhou "…"` para cada coisa que precisa estar certa |
| `consulta.sql` | a consulta com defeito (ou o modelo do arquivo): o `make cenario` copia para `chamados/<c>.sql` |
| outros `.sql` | o que o `abrir.sh` roda para montar o problema (no Pleno: os dados, o relatório, o rastreio) |

Os três `.sh` rodam dentro do motor, `scripts/cenario.sh` (bash puro, como o do `jornada_dados`),
com as funções `precisa_no_ar`, `oltp`, `sql_oltp`, `historico_carregado`, e as do DW: `dw`, `sql_dw`,
`dw_carregado` (a etapa 7 feita) e `carga_dw` (os passos do `make etl`, em silêncio). `oltp_sessao` e
`dw_sessao` leem vários comandos da entrada, numa sessão só, para testar algo dentro de uma
transação desfeita. O estado do aluno fica em
`.cenarios/` e `chamados/`, os dois fora do git. As views ficam no schema `chamados`, que o
`make conferir-oltp` não olha.

## As regras

* **Nenhum atalho resolve.** Gabarito, reset ou reiniciar os serviços não fecham chamado.
* **Só vale com o chamado aberto:** sem o `make cenario`, o `make conferir c=` reprova.
* **A conferência não usa número fixo:** o histórico muda com o dia da carga, então a conta certa é
  feita na hora, a partir das tabelas.
* **A última linha diz o que falta**, em português: é ela que a Jornada mostra.
* **O repositório não sabe de moedas.** O relógio, o preço das dicas e as moedas são da Jornada.
* **Sem solução aqui:** o repositório é público. As soluções ficam num lugar privado.

## Os três do Júnior

| | O defeito | O que o `abrir.sh` cria |
|---|---|---|
| `j1` | a view soma o total do pedido uma vez por item | a view `chamados.faturamento_mensal` |
| `j2` | um `INNER JOIN` esconde quem nunca comprou | 3 clientes novos, sem pedido, e a view `chamados.clientes_compras` |
| `j3` | nada limita os valores de `pedidos.status` | um pedido com status "banana" (com um item, para o faturamento continuar batendo) |

A regra que o aluno cria no `j3` fica no banco depois do `make cenario c=0`: é trabalho dele. Para
abrir o `j3` de novo, é preciso apagá-la (o `abrir.sh` explica como).

## Os três do Pleno

Pedem a etapa 7 feita (o DW novo, carregado pelo `make etl`; o `p3` só usa o transacional). A causa
fica escondida, às vezes nos dois bancos, e a conferência olha também o que estava certo.

| | O defeito | O que o `abrir.sh` cria |
|---|---|---|
| `p1` | a rotina de mudança de endereço reescreve o endereço antigo, e o DW, sem versão nova, foi "corrigido" na mão | a rotina `chamados.mudar_endereco`, a cliente Lívia (8 pedidos, antes e depois de mudar de Campinas para Recife), duas cargas do DW e a view `chamados.vendas_por_cidade` |
| `p2` | a view lê a `fato_pedidos` (uma linha por item, só o último pagamento) e conta pedido cancelado como recusa; o DW não tem o grão da tentativa | mais duas tentativas, também recusadas, para cada cartão recusado nos últimos 90 dias, uma carga do DW e a view `chamados.recusa_por_forma` |
| `p3` | a busca do último evento converte `id_pedido` (varchar) para inteiro, e nenhum índice serve | a tabela `chamados.rastreamento` (cerca de 2 milhões de linhas, 180 MB) e as views do painel da logística |

* O `p1` roda os passos do ETL ao abrir e ao desfazer (alguns segundos). A conferência recusa um DW
  refeito do zero: o histórico da Lívia se perderia, e é isso que o chamado pede para salvar.
* A tabela `fato_pagamentos` que o aluno cria no `p2` fica no DW depois do `make cenario c=0`: é
  trabalho dele (o `make metabase-sync` a mostra no Metabase).
* O `p3` pede pedidos `enviado` no transacional (o `make streaming-fundo` cria mais, se faltar).

## Testar

```bash
make testar-cenarios            # abre, reprova, pede as 3 dicas e desfaz cada chamado
make testar-cenarios s=PASTA    # e roda PASTA/<c>.sh (a solução) e confere que passa
```

Com `s=PASTA`, cada `PASTA/<c>.errada*.sh` (uma solução errada ou pela metade) roda antes da certa e
precisa ser **recusada**; depois de cada uma, o chamado é aberto de novo. Se existir
`PASTA/<c>.limpar.sh`, ele roda depois de cada solução (no `j3`, apaga a regra). O teste guarda e
devolve o estado do aluno.
