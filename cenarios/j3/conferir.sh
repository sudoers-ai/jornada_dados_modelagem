# j3: o pedido pago, nenhum status inventado, o banco recusa o que nao existe e aceita os 7
precisa_no_ar postgres_oltp
id=$(cat "$ESTADO/j3.pedido" 2>/dev/null)
VALIDOS="criado pago separado enviado entregue cancelado devolvido"
lista="'criado','pago','separado','enviado','entregue','cancelado','devolvido'"
s=$(oltp "SELECT status FROM public.pedidos WHERE id = ${id:-0}")
if [ -z "$s" ]; then falhou "o pedido $id sumiu: ele é de verdade e precisa continuar lá, como pago"
elif [ "$s" = pago ]; then passou "o pedido $id está como pago"
else falhou "o pedido $id está como '$s'; o certo é 'pago'"; fi
inventados=$(oltp "SELECT count(*) FROM public.pedidos WHERE status NOT IN ($lista)")
[ "$inventados" = 0 ] && passou "nenhum pedido com status inventado" || falhou "$inventados pedido(s) com status que não existe"
# as tentativas rodam dentro de uma transacao desfeita: nada muda no banco
if [ -n "$s" ]; then
  if oltp "BEGIN; UPDATE public.pedidos SET status = 'banana' WHERE id = $id; ROLLBACK;" >/dev/null; then
    falhou "o banco ainda aceita o status 'banana': falta a regra"
  else
    passou "o banco recusa um status que não existe"
    recusados=""
    for v in $VALIDOS; do
      oltp "BEGIN; UPDATE public.pedidos SET status = '$v' WHERE id = $id; ROLLBACK;" >/dev/null || recusados="$recusados $v"
    done
    [ -z "$recusados" ] && passou "e continua aceitando os 7 status que existem" || falhou "a regra recusa status que existem:$recusados"
  fi
fi
