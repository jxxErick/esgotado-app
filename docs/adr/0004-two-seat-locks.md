# ADR 0004 — Duas travas de assento atrás da mesma interface

**Status:** aceita · **Data:** 10/12/2026

## Contexto

O requisito nº 1 é não reservar nem vender o mesmo assento para duas pessoas, com o booking rodando em duas instâncias e milhares de pessoas clicando ao mesmo tempo.

## Decisão

Interface `SeatLockStrategy` com duas implementações, escolhidas por `soldout.booking.seat-lock`:

1. **`PostgresSeatLockStrategy` (padrão):** `UPDATE … WHERE status = 'AVAILABLE'` para todos os assentos do pedido; se alterou menos linhas do que o pedido, a transação volta inteira.
2. **`RedisSeatLockStrategy`:** um script Lua tudo-ou-nada no Redis como catraca rápida; quem passa ainda faz o mesmo UPDATE condicional, que continua sendo a fonte da verdade.

As duas herdam o mesmo `SeatLockStrategyContract` (500 threads no mesmo assento, holds sobrepostos, soltar, vencer) e são comparadas no k6.

## Alternativas descartadas

| Alternativa | Por que não |
|---|---|
| Trava em memória (`synchronized`, `ConcurrentHashMap`) | Não funciona com duas instâncias |
| `SELECT … FOR UPDATE` e depois `UPDATE` | Duas idas ao banco por pedido, mesma garantia do UPDATE condicional |
| Só lock otimista (`@Version`) | Sob disputa forte vira uma tempestade de retentativas |

## Consequências

- **Bom:** a garantia mora no banco; o Redis só alivia a pressão. O contrato comum é a prova de Liskov que dá para mostrar.
- **Custo:** duas implementações para manter; a do Redis precisa limpar a trava ao soltar ou vencer.

## Resultado na prova de carga (Marco 9)

Com 5 mil compradores para 500 assentos ([design, §14](../02-design.md#14-prova-de-carga)), as duas travas venderam todos os lugares sem nenhuma duplicidade, com e sem fila. Nesta máquina elas empatam em tempo: o gargalo da abertura é a CPU e a memória do booking, e a diferença entre as duas fica dentro da variação de uma rodada para outra. A catraca do Redis também chega tarde no pedido: antes dela, o booking já travou o cliente, leu a venda e gravou a reserva no banco. Para ela aliviar o banco de verdade, teria de vir antes desse trabalho.
