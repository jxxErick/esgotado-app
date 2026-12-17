# Esgotado — Design

> **Versão:** 0.1 · **Data:** 10/12/2026
> **Base:** [01-requirements.md](01-requirements.md) · **Padrões:** [04-code-standards.md](04-code-standards.md) · **Decisões:** [adr/](adr/)

---

## 1. Visão geral

```
                 navegador (Angular): vitrine · mapa ao vivo · checkout · ingressos · portaria · organizador · caos
                                                      │
                                          :8040 nginx │  /auth ──► Keycloak (OIDC)
                                                      ▼ /api
                                          ┌───────────────────────┐
                                          │        gateway        │  JWT · rate limit (Redis) · rotas · balanceamento
                                          └───┬────────┬───────┬──┘
                         ┌────────────────────┘        │       └──────────────────┐
                         ▼                             ▼                          ▼
               ┌───────────────────┐       ┌───────────────────────┐   ┌───────────────────┐   HTTP   ┌───────────────┐
               │  catalog-service  │       │ booking-service  (×2) │   │  payment-service  │ ───────► │ psp-simulator │
               │  eventos, locais, │       │ fila, holds, pedidos, │   │ cobranças, webhook│ ◄─────── │ (banco falso) │
               │  setores, preços  │       │ ingressos, check-in   │   │ estornos          │  webhook └───────────────┘
               └─────────┬─────────┘       └─────┬───────────┬─────┘   └─────────┬─────────┘
                         │ catalog_db            │ booking_db│ Redis             │ payment_db
                         ▼                       ▼           ▼                   ▼
               ═══════════════════════════════════ Kafka ═══════════════════════════════════════
                 catalog.events            order.events            payment.events            seat.status
```

- **Três microsserviços de domínio**, cada um com o seu banco (usuário próprio no Postgres) e a sua imagem Docker. Eles nunca leem a tabela um do outro: conversam por **Kafka**.
- **Gateway** e **psp-simulator** são infraestrutura: o primeiro é a porta única, o segundo finge ser o banco.
- O **booking** roda com **duas instâncias** de propósito: toda trava precisa funcionar entre processos.
- Por que três serviços, e por que estes: [ADR 0001](adr/0001-three-microservices.md).

## 2. Serviços

| Serviço | Porta interna | Banco | Publica | Consome |
|---|---|---|---|---|
| `gateway` | 8080 | — (Redis para rate limit) | — | — |
| `catalog-service` | 8081 | `catalog_db` | `catalog.events` | — |
| `booking-service` ×2 | 8082 | `booking_db` + Redis | `order.events`, `seat.status` | `catalog.events`, `payment.events`, `seat.status` |
| `payment-service` | 8083 | `payment_db` | `payment.events` | `order.events` |
| `psp-simulator` | 8084 | memória | webhooks HTTP | — |
| `frontend` (nginx) | 80 → **8040** no host | — | — | — |
| `keycloak` | 8080 (em `/auth`) | `keycloak` | — | — |

A estrutura de pastas de cada serviço está em [04-code-standards.md §1](04-code-standards.md#1-estrutura-de-pastas).

## 3. Dados

### 3.1 `catalog_db`

| Tabela | Colunas principais |
|---|---|
| `venue` | `id`, `organizer_id`, `name`, `city`, `address`, `created_at` |
| `sector` | `id`, `venue_id`, `name`, `row_count`, `seats_per_row`, `position` |
| `seat` | `id`, `sector_id`, `row_label` (A, B…), `number`; único (`sector_id`, `row_label`, `number`) |
| `event` | `id`, `organizer_id`, `venue_id`, `title`, `description`, `category`, `starts_at`, `status` (DRAFT, PUBLISHED), `max_seats_per_order`, `waiting_room_enabled`, `admission_batch_size`, `admission_interval_seconds`, `created_at`, `published_at`, `version` |
| `event_price` | `event_id`, `sector_id`, `price`; PK (`event_id`, `sector_id`) |
| `outbox_message` | ver §6 |

### 3.2 `booking_db`

| Tabela | Colunas principais |
|---|---|
| `event_sale` | `id` (= id do evento), `organizer_id`, `title`, `venue_name`, `city`, `starts_at`, `max_seats_per_order`, `waiting_room_enabled`, `admission_batch_size`, `admission_interval_seconds` — cópia local do que o catálogo publicou |
| `event_seat` | `id`, `event_id`, `seat_id`, `sector_id`, `sector_name`, `row_label`, `number`, `price`, `position` (ordem no mapa, como o catálogo publicou), `status` (AVAILABLE, HELD, SOLD), `hold_id`, `version`, `updated_at`; único (`event_id`, `seat_id`) |
| `hold` | `id`, `event_id`, `customer_id`, `idempotency_key`, `status` (ACTIVE, CONVERTED, RELEASED, EXPIRED), `expires_at`, `created_at`, `ended_at`, `version`; único (`customer_id`, `idempotency_key`); índice único parcial (`event_id`, `customer_id`) onde `status = 'ACTIVE'` |
| `customer_order` | `id`, `hold_id` (único), `event_id`, `customer_id`, `status`, `payment_method`, `total_amount`, `expires_at` (o mesmo do hold: é o prazo para pagar), `created_at`, `updated_at`, `confirmed_at`, `version` |
| `order_item` | `id`, `order_id`, `position`, `seat_id`, `sector_name`, `row_label`, `number`, `ticket_type` (FULL, HALF), `unit_price`, `service_fee`; único (`order_id`, `position`) |
| `ticket` | `id`, `order_id`, `event_id`, `customer_id`, `seat_id`, rótulos do assento, `ticket_type`, `code`, `status` (VALID, USED), `issued_at`, `checked_in_at`, `checked_in_gate`, `version`; único (`event_id`, `seat_id`): um assento nunca tem dois ingressos |
| `signing_key` | `id`, `algorithm`, `public_key`, `private_key`, `created_at` — o par Ed25519 dos ingressos nasce no primeiro boot |
| `outbox_message`, `processed_message` | ver §6 |

Redis (booking): `seat-lock:{eventId}:{seatId}` (trava rápida, §5) e a fila de cada evento (§7.5): `waiting-room:{eventId}:queue` (ZSET, nota = ordem de chegada), `waiting-room:{eventId}:arrivals` (o contador dessa ordem), `waiting-room:{eventId}:admitted` (ZSET, nota = fim do passe) e `waiting-room:{eventId}:admission-lock`. As chaves da fila somem quando o show começa.

### 3.3 `payment_db`

| Tabela | Colunas principais |
|---|---|
| `payment` | `id` (é a `Idempotency-Key` da cobrança), `order_id` (único), `customer_id`, `amount`, `method` (PIX, CARD), `status`, `psp_charge_id`, `pix_copy_paste`, `attempts`, `next_attempt_at`, `expires_at`, `created_at`, `updated_at`, `approved_at`, `version` |
| `refund` | `id` (é a `Idempotency-Key` do estorno), `payment_id` (único), `amount`, `status` (REQUESTED, COMPLETED), `psp_refund_id`, `reason`, `attempts`, `next_attempt_at`, `created_at`, `completed_at`, `version` |
| `webhook_receipt` | `event_id` (id do webhook no banco, PK), `charge_id`, `type`, `received_at` — webhook repetido é ignorado |
| `outbox_message`, `processed_message` | ver §6 |

## 4. Mensagens

**Formato.** Chave = id do agregado (garante a ordem por pedido ou por evento). Valor = JSON do `record` da mensagem. Cabeçalhos: `message-id` (UUID), `message-type`, `occurred-at` (ISO-8601) e o `traceparent` do tracing. Nenhum serviço compartilha classe com outro: cada um tem o seu `record` em `dto/`, e os exemplos abaixo são o contrato.

| Tópico | Chave | Produtor | Consumidores | Tipos |
|---|---|---|---|---|
| `catalog.events` | eventId | catalog | booking | `EventPublished` |
| `order.events` | orderId | booking | payment | `OrderPlaced`, `OrderExpired`, `RefundRequested` |
| `payment.events` | orderId | payment | booking | `PaymentApproved`, `PaymentDeclined`, `PaymentRefunded` |
| `seat.status` | eventId | booking | booking (todas as instâncias, para o SSE) | `SeatsChanged` |

```jsonc
// EventPublished: assentos agrupados por setor, e um local de 5.000 lugares cabe em ~300 KB (o limite do Kafka é 1 MB)
{ "eventId": "…", "organizerId": "…", "title": "Banda X — Turnê 2027", "category": "SHOW",
  "venueName": "Arena Centro", "city": "São Paulo", "startsAt": "2027-03-20T23:00:00Z", "maxSeatsPerOrder": 4,
  "waitingRoom": { "enabled": true, "batchSize": 50, "intervalSeconds": 10 },
  "sectors": [ { "sectorId": "…", "name": "Cadeira Inferior", "price": 180.00,
                 "seats": [ { "seatId": "…", "row": "A", "number": 1 } ] } ] }

// OrderPlaced
{ "orderId": "…", "customerId": "…", "eventId": "…", "amount": 396.00, "paymentMethod": "PIX", "expiresAt": "…" }
// OrderExpired
{ "orderId": "…" }
// RefundRequested
{ "orderId": "…", "reason": "ORDER_EXPIRED" }

// PaymentApproved
{ "orderId": "…", "paymentId": "…", "amount": 396.00, "approvedAt": "…" }
// PaymentDeclined
{ "orderId": "…", "paymentId": "…", "reason": "CARD_DECLINED" }
// PaymentRefunded
{ "orderId": "…", "paymentId": "…", "amount": 396.00, "refundedAt": "…" }

// SeatsChanged
{ "eventId": "…", "seats": [ { "seatId": "…", "status": "HELD" } ] }
```

**Um listener por tópico.** Cada serviço lê um tópico com um único `@KafkaListener` que despacha pelo `message-type` (`OrderEventsListener` no payment, `PaymentResultListener` no booking). As mensagens de um pedido têm a mesma chave e caem na mesma partição, então chegam na ordem em que saíram: um `OrderExpired` nunca passa na frente do `OrderPlaced`. Dois listeners no mesmo grupo dividiriam as partições entre si; em grupos diferentes, perderiam essa ordem.

Por que Kafka e como nada se perde nem duplica: [ADR 0003](adr/0003-kafka-outbox-inbox.md) e §6.

## 5. Concorrência de assentos

A regra nº 1 (RF11) mora numa interface, `SeatLockStrategy`, com duas implementações que passam no **mesmo** teste de contrato ([ADR 0004](adr/0004-two-seat-locks.md)):

**`PostgresSeatLockStrategy`:** um UPDATE condicional, tudo ou nada na mesma transação:

```sql
update event_seat
   set status = 'HELD', hold_id = :holdId, version = version + 1, updated_at = :now
 where id in (select id from event_seat
               where event_id = :eventId and seat_id in (:seatIds) and status = 'AVAILABLE'
               order by seat_id
                 for update)
```

Se o número de linhas alteradas for menor que o de assentos pedidos, a transação volta inteira (`SeatUnavailableException` → 409). Duas transações no mesmo assento: a segunda espera o lock da linha, reavalia o `where` depois do commit da primeira e não encontra mais `AVAILABLE`. As linhas são travadas na ordem de `seat_id`, então dois pedidos sobrepostos esperam um pelo outro em vez de dar deadlock.

**`RedisSeatLockStrategy`:** uma catraca rápida antes do banco. Um script Lua faz `SET seat-lock:{eventId}:{seatId} holdId PX ttl` para todos os assentos só se nenhum existir (tudo ou nada, atômico no Redis). Só quem passa pela catraca chega ao mesmo UPDATE condicional, que continua sendo o cartório (fonte da verdade). Sob disputa, o Redis recusa em microssegundos sem ocupar conexão do Postgres. A trava no Redis dura o mesmo que o hold; se a transação não confirma, ela volta na hora. Se o Redis cair, a reserva segue só pelo banco, que nunca deixou de ser a fonte da verdade.

**Contrato (as duas passam):** 500 threads virtuais pedem o mesmo assento → exatamente 1 hold; holds sobrepostos (A+B × B+C) → nunca os dois; soltar libera para o próximo; um hold vencido libera os assentos.

**Escolha:** `soldout.booking.seat-lock=postgres|redis` (padrão `postgres`). O k6 compara as duas (Marco 9).

**Vencimento:** `HoldExpirationService` roda a cada 5 s em todas as instâncias e pega os holds vencidos com `for update skip locked` (cada instância pega um lote diferente).

**Um pedido por vez por cliente:** o `HoldService` abre a transação com `pg_advisory_xact_lock(1, hashtext(customerId))`. Assim a conferência da `Idempotency-Key` e a regra de um hold ativo por evento não disputam corrida entre as duas instâncias; o índice único parcial fica de rede de segurança.

## 6. Outbox e inbox

- **Outbox:** a mensagem de negócio é gravada em `outbox_message` (`id`, `sequence_number`, `topic`, `message_key`, `message_type`, `payload`, `created_at`, `published_at`) na **mesma transação** da mudança. O `OutboxRelayService` lê a cada 200 ms o que não foi publicado, na ordem de `sequence_number`, envia ao Kafka (`acks=all`, idempotente) e marca `published_at`. Só um relay publica por vez (`pg_try_advisory_xact_lock`), o que mantém a ordem mesmo com duas instâncias. Publicadas há mais de 7 dias são apagadas por um job.
- **Inbox:** o consumidor grava o `message-id` em `processed_message` na mesma transação do efeito. Mensagem repetida encontra o id e é ignorada: efeito exatamente uma vez.
- **Erro no consumidor:** 3 tentativas com backoff; depois vai para `<tópico>.DLT`.
- **Exceção consciente:** `SeatsChanged` só serve para a tela. Ela sai **depois do commit**, sem outbox; perder uma é inofensivo, porque o cliente recarrega o mapa ao reconectar.

## 7. Fluxos

### 7.1 Compra (caminho feliz)

1. `POST /holds` → a trava segura os assentos (§5), grava o hold (10 min) e, depois do commit, publica `SeatsChanged` (HELD).
2. `POST /orders` → aplica as regras de preço, grava o pedido `PENDING_PAYMENT` + outbox `OrderPlaced`.
3. payment consome `OrderPlaced` → grava `payment` `PENDING` e faz o commit → **fora da transação** chama o simulador (`POST /charges`, com circuit breaker, retry e timeout; o Pix leva o prazo do pedido) → um segundo commit curto grava `AWAITING_PAYMENT` com o Pix copia e cola. Uma conexão do banco nunca fica presa esperando o banco.
4. A tela consulta `GET /api/payments/orders/{id}` até o Pix aparecer; o cliente "paga no app do banco" (`POST /api/psp/charges/{id}/pay`).
5. O simulador manda o webhook `charge.paid` (HMAC) → payment confere assinatura, idempotência e estado → `APPROVED` + outbox `PaymentApproved`.
6. booking consome `PaymentApproved` → pedido `CONFIRMED`, assentos `SOLD`, hold `CONVERTED`, ingressos emitidos com QR assinado → `SeatsChanged` (SOLD).

### 7.2 Desvios

| Situação | O que acontece |
|---|---|
| Pedido vence sem pagamento | O job de vencimento libera os assentos, marca hold `EXPIRED` e pedido `EXPIRED` + outbox `OrderExpired` → payment cancela a cobrança no banco. Se o cancelamento não chegar, o Pix vence sozinho no banco, porque nasceu com o prazo do pedido |
| Cartão recusado | Webhook `charge.declined` → `PaymentDeclined` → pedido `CANCELLED`, hold `RELEASED`, assentos livres |
| Pagou depois de vencer | **O dinheiro sempre ganha:** `charge.paid` aprova o pagamento mesmo `CANCELLED` ou `EXPIRED`. `PaymentApproved` encontra o pedido `EXPIRED` → pedido `REFUND_PENDING` + outbox `RefundRequested` → payment estorna no banco (estorno que falha volta a ser tentado até o banco aceitar) → webhook `charge.refunded` → `PaymentRefunded` → pedido `REFUNDED` |
| Banco fora do ar | O pagamento fica `PENDING`; um job refaz a cobrança com backoff exponencial (até 60 s) enquanto o pedido não vence. O circuit breaker abre depois de 50% de falhas e evita martelar o banco |
| Webhook duplicado | `webhook_receipt` já tem o id → 200 e nada muda |
| Webhook atrasado ou fora de ordem | A máquina de estados do `payment` só aceita transições válidas; o resto é ignorado |
| Pagamento aprovado e vencimento no mesmo instante | Os dois travam a linha do hold antes de mexer no pedido, e quem trava primeiro decide. Se o pagamento chega antes do job de vencimento, o pedido confirma, mesmo com o prazo recém-passado; se o job chega antes, o pagamento vira estorno |
| Webhook chega antes da resposta do `POST /charges` | `PENDING` também aceita `APPROVED`; a resposta que chega depois só guarda o id da cobrança e não desfaz nada |
| Pagamento cancelado enquanto a cobrança estava sendo criada | A resposta do banco encontra o pagamento encerrado, e o payment cancela essa cobrança na hora |

### 7.3 Estados

```
Pedido:     PENDING_PAYMENT ──aprovado──► CONFIRMED
            PENDING_PAYMENT ──recusado──► CANCELLED
            PENDING_PAYMENT ──venceu────► EXPIRED ──aprovado depois──► REFUND_PENDING ──estornado──► REFUNDED
Hold:       ACTIVE ──► CONVERTED | RELEASED | EXPIRED
Assento:    AVAILABLE ⇄ HELD ──► SOLD
Pagamento:  PENDING ──► AWAITING_PAYMENT ──► APPROVED ──► REFUNDED
                                    └──► DECLINED | CANCELLED | EXPIRED ──pago depois──► APPROVED
Ingresso:   VALID ──► USED
Evento:     DRAFT ──► PUBLISHED
```

### 7.4 Check-in

O QR carrega `base64url(json) + "." + base64url(assinatura Ed25519)`, com o id do ingresso e do evento. A portaria manda `POST /check-ins` com o evento que está conferindo, o nome do portão (até 40 caracteres) e o texto do QR. O booking confere a assinatura e faz:

```sql
update ticket set status = 'USED', checked_in_at = :now, checked_in_gate = :gate, version = version + 1
 where id = :ticketId and status = 'VALID'
```

1 linha → **VÁLIDO**, com setor, fileira, assento e tipo (na meia, a tela pede o documento); 0 linhas → **JÁ USADO**, com a hora e o portão da primeira entrada; assinatura ruim, QR que não é do Esgotado, ingresso que não está nas vendas ou de outro evento → **INVÁLIDO**, com o motivo (e, se for de outro evento, qual evento e quando). A resposta é sempre 200, porque a portaria precisa de uma resposta para qualquer QR; só o evento da própria portaria fora das vendas dá 404.

Dois portões ao mesmo tempo (RF23): no READ COMMITTED do Postgres, o segundo `UPDATE` espera a trava da linha, reavalia o `where` na versão confirmada e não muda nada. O booking então relê a linha (o contexto do JPA é limpo depois do `UPDATE`) e responde JÁ USADO com a hora e o portão de quem venceu. A hora vai truncada em microssegundos, a precisão do Postgres, para as duas respostas dizerem o mesmo instante; o `version` sobe junto porque a entidade usa trava otimista.

`GET /check-ins/events` dá à portaria os eventos que ela pode conferir: os que começaram até 12 h atrás (ainda chega gente atrasada) e os próximos, até 50, por data.

### 7.5 Fila virtual

Cada passo é um script Lua só, então nada fica pela metade entre as duas instâncias; as chaves levam o `{eventId}` como hash tag, como a trava dos assentos.

1. `POST /waiting-room/{eventId}/join` → quem tem passe válido recebe o passe de novo; quem não está na fila entra com `ZADD` e a nota do contador (`INCR waiting-room:{eventId}:arrivals`), então a ordem é a que o Redis viu, venha o cliente por qualquer instância. Entrar de novo não perde o lugar. Responde como o `GET`.
2. `AdmissionService` roda a cada segundo nas duas instâncias. Para cada evento com fila ainda à venda, um script cria a `admission-lock` com `SET NX PX <intervalo do evento>` e, só se criou, tira o próximo lote (`ZPOPMIN batchSize`) e põe cada um em `admitted` com o fim do passe como nota. A trava é ao mesmo tempo o "uma instância por vez" e o ritmo: o lote seguinte só sai quando ela vence. Fila vazia não cria trava: quem chega quando ninguém entrou no último intervalo passa no segundo seguinte.
3. `GET /waiting-room/{eventId}` devolve `WAITING` com a posição, o tempo estimado e quando perguntar de novo (`retryAfterSeconds`: logo depois do próximo lote, no máximo 30 s), ou `ADMITTED` com o **passe** e a validade de 15 min. A estimativa é o que falta da trava + 1 s do job + intervalo × lotes na frente, sendo os lotes na frente `(posição − 1) / batchSize` arredondado para baixo. Quem não está na fila nem tem passe recebe 404, e a tela entra de novo.
4. O passe é `base64url(evento:cliente:validade)` + `.` + `base64url(HMAC-SHA256)` (§9), e qualquer instância confere sem perguntar ao Redis. Em evento com fila, `POST /holds` exige o cabeçalho `X-Queue-Pass` com um passe válido daquele cliente para aquele evento; sem passe, vencido, de outra pessoa ou de outro evento, 403 `urn:soldout:problem:queue-pass` com o título "Fila virtual". O passe só abre a reserva: a reserva feita vale os seus 10 minutos mesmo que o passe vença no meio.
5. O passe que vence sem uso sai de `admitted` (no próximo lote, ou quando o cliente pergunta), e entrar de novo põe o cliente no fim da fila.

## 8. API

Pelo gateway, tudo fica em `/api/<serviço>/…`; dentro do serviço a rota não tem prefixo. Erros em Problem Details com `title` e `detail` em pt-BR.

**catalog-service** (`/api/catalog`)

| Método | Rota | Quem | O que faz |
|---|---|---|---|
| POST | `/venues` | organizer | Cria o local com setores e gera os assentos |
| GET | `/venues` | organizer | Os meus locais |
| GET | `/venues/{id}` | organizer dono | Local com setores |
| POST | `/events` | organizer | Cria o evento em rascunho |
| GET | `/events/mine` | organizer | Os meus eventos (rascunhos inclusive) |
| PUT | `/events/{id}/prices` | organizer dono | Preço por setor |
| POST | `/events/{id}/publish` | organizer dono | Publica e abre as vendas |
| GET | `/events?q=&category=&city=` | público | Vitrine |
| GET | `/events/{id}` | público | Evento publicado com setores e preços |

**booking-service** (`/api/booking`)

| Método | Rota | Quem | O que faz |
|---|---|---|---|
| GET | `/events/{eventId}/seats` | público | Mapa com status |
| GET | `/events/{eventId}/seats/stream` | público | SSE com `SeatsChanged` |
| GET | `/events/{eventId}/sales` | organizer dono | Painel de vendas |
| POST | `/holds` | customer | Segura assentos (`Idempotency-Key`; `X-Queue-Pass` se houver fila) |
| GET / DELETE | `/holds/{id}` | dono | Consulta / solta |
| POST | `/orders` | customer | Fecha o pedido a partir do hold |
| GET | `/orders`, `/orders/{id}` | dono | Meus pedidos / status |
| GET | `/tickets` | customer | Meus ingressos com QR |
| GET | `/check-ins/events` | gate | Eventos que a portaria pode conferir |
| POST | `/check-ins` | gate | Lê o QR: VÁLIDO, JÁ USADO ou INVÁLIDO (sempre 200) |
| POST | `/waiting-room/{eventId}/join` | customer | Entra na fila |
| GET | `/waiting-room/{eventId}` | customer | Posição ou passe |

**payment-service** (`/api/payments`)

| Método | Rota | Quem | O que faz |
|---|---|---|---|
| GET | `/orders/{orderId}` | dono | Status do pagamento e Pix copia e cola |
| POST | `/webhooks/psp` | só o banco (HMAC, rede interna) | Recebe o webhook (`charge.paid`, `charge.declined`, `charge.cancelled`, `charge.expired`, `charge.refunded`); responde 204, inclusive para um evento repetido. O gateway não expõe esta rota |

**psp-simulator** (`/api/psp`, só as rotas do "app do banco" e do caos)

| Método | Rota | Quem | O que faz |
|---|---|---|---|
| POST | `/charges` | payment (`X-Api-Key`) | Cria a cobrança (`Idempotency-Key`) |
| GET | `/charges/{id}` | aberto | Dados da cobrança para a tela do banco |
| POST | `/charges/{id}/pay` | aberto | "Pagar no app do banco" |
| POST | `/charges/{id}/cancel` | payment (`X-Api-Key`) | Cancela |
| POST | `/charges/{id}/refunds` | payment (`X-Api-Key`) | Estorna (`Idempotency-Key`) |
| GET / PUT | `/chaos` | admin (pelo gateway) | Lê e muda o modo caos |

## 9. Segurança

- **Keycloak** (realm `soldout`): cliente `soldout-web` (público, PKCE S256) para o site; cliente `soldout-cli` (público, *direct access grants*) só para scripts e k6. Papéis de realm `customer`, `organizer`, `gate`, `admin`. Usuários de demonstração no `infra/keycloak/realm-soldout.json`.
- **Emissor único:** o Keycloak emite tudo com `iss = http://localhost:8040/auth/realms/soldout` (`KC_HOSTNAME`); os serviços baixam as chaves pela rede interna (`jwk-set-uri`) e conferem o emissor.
- **Defesa em profundidade:** o gateway valida o JWT e **cada serviço valida de novo**; papel por rota; dono conferido no service (`customerId = sub`). Cada serviço tem uma tabela com todas as rotas e os papéis que podem chamá-las, conferida contra todos os papéis e sem token (`RouteSecurityTest`); rota nova sem linha na tabela quebra o build.
- **Webhook:** `X-Psp-Signature: sha256=hex(HMAC(segredo, timestamp + "." + corpo))`, `X-Psp-Timestamp` (recusa diferença > 5 min), comparação em tempo constante. A idempotência usa o `eventId` de dentro do corpo assinado; o `X-Psp-Event-Id` não é assinado e por isso precisa bater com ele.
- **Ingresso:** Ed25519; o par nasce no primeiro boot e fica em `signing_key` (ou vem do ambiente).
- **Passe da fila:** HMAC-SHA256 com segredo compartilhado pelas duas instâncias do booking (`QUEUE_PASS_SECRET`, com 32 caracteres ou mais; sem ele o booking não sobe), conferido em tempo constante.
- **Segredos:** só no ambiente (`.env`, fora do git). O `.env.example` traz valores de demonstração para rodar local.

## 10. Gateway

| Rota pública | Destino | Observação |
|---|---|---|
| `/api/catalog/**` | `catalog-service` | GET da vitrine e do evento é público |
| `/api/booking/**` | `lb://booking-service` (2 instâncias) | Rate limit em `POST /holds` e em `/waiting-room/**`: 5/s por usuário, rajada de 10 (Redis) |
| `GET /api/payments/orders/{orderId}` | `payment-service` | Só essa rota: o webhook fica na rede interna |
| `GET /api/psp/charges/{id}`, `POST /api/psp/charges/{id}/pay`, `GET`/`PUT /api/psp/chaos` | `psp-simulator` | Lista fechada: criar, cancelar e estornar cobrança só pela rede interna; caos só `admin` |

Pagamento e banco são **lista fechada** (só o que está na tabela passa); catálogo e booking passam inteiros, porque cada serviço confere os próprios papéis.

**Token.** O gateway é resource server: confere assinatura (chaves do Keycloak pela rede interna), validade e emissor antes de qualquer rota privada, e repassa o mesmo token ao serviço, que confere de novo (§9). Sem token passam só a vitrine e o evento, o mapa e o mapa ao vivo e o "app do banco" (ver e pagar a cobrança, como quem tem o QR do Pix). O caos do banco é só `admin`, porque o simulador não tem login próprio. O resto de `/api/**` pede token, e fora de `/api` tudo é negado.

**Erros do próprio gateway** saem em Problem Details, no mesmo formato dos serviços: 401 (`WWW-Authenticate: Bearer`, ou `Bearer error="invalid_token"` quando veio um token que não vale), 403, 404 (rota que não existe, inclusive as internas), 429, 503 (serviço fora do ar ou nenhuma instância viva) e 504. O que um serviço responde passa intacto.

**Rate limit.** Um balde de fichas no Redis por rota e por usuário (o `sub` do token): 5 fichas voltam por segundo e cabem até 10. Sem ficha, 429 com `Retry-After: 1`; toda resposta das rotas limitadas traz os cabeçalhos `X-RateLimit-*`. O balde conta o tempo em segundos inteiros, então uma rajada que cruza a virada do segundo ganha as 5 fichas do segundo seguinte. Reserva e fila têm baldes separados: quem espera na fila consultando a posição não gasta as fichas da reserva. Se o Redis cair, o limite abre: um limite frouxo por alguns segundos é melhor que a venda parada. `RATE_LIMIT_PER_SECOND` e `RATE_LIMIT_BURST` mudam os números (a prova de carga do Marco 9 vai precisar).

**Duas instâncias do booking.** O Spring Cloud LoadBalancer reveza entre as duas, e o health check pergunta a cada 5 s pelo `/actuator/health/readiness` de cada uma: a que não está pronta sai da roda até voltar. Nos segundos antes de ele perceber uma queda, a conexão que não abre (recusada, 2 s sem resposta ou um nome que o DNS do Docker já não resolve) vai para a outra instância, qualquer que seja o método, porque esse pedido nunca chegou ao serviço. Pedido que chegou a uma instância nunca é reenviado.

**SSE** passa direto, sem buffer no gateway nem no nginx. Cada stream fica preso a uma instância; a mudança feita na outra chega pelo Kafka (`seat.status`, §4).

**nginx** procura o gateway e o Keycloak no DNS do Docker a cada 10 s: um container recriado com outro endereço é achado sem reiniciar o nginx.

## 11. Front (Angular 22)

| Rota | Tela | Quem |
|---|---|---|
| `/` | Vitrine com busca (texto, categoria, cidade e página ficam no endereço) | todos |
| `/eventos/:id` | Evento + mapa de assentos ao vivo | todos (reservar: customer) |
| `/eventos/:id/fila` | Sala de espera do evento com fila | customer |
| `/checkout/:holdId` | Inteira/meia, forma de pagamento, contagem regressiva | customer |
| `/pedidos` | Meus pedidos | customer |
| `/pedidos/:id` | Pix (QR + copia e cola), status ao vivo, estorno | customer |
| `/banco/:chargeId` | "App do banco" simulado, sem a barra da loja | aberto (quem tem o Pix) |
| `/ingressos` | Meus ingressos com QR | customer |
| `/portaria` | Evento e portão, leitura pela câmera ou por leitor USB, resposta grande | gate |
| `/organizador`, `/organizador/locais`, `/organizador/eventos/novo`, `/organizador/eventos/:id` | Meus eventos, locais, novo evento, preços, publicar e painel de vendas | organizer |
| `/admin/caos` | Modo caos do banco (Marco 8) | admin |
| `/sem-acesso` | Conta logada sem o papel da tela | todos |

Estrutura: `src/app/core/` (auth, interceptors, layout e o que mais de uma tela usa: components, models, pipes, services) e `src/app/features/<tela>/` com `pages/`, `components/`, `services/` e `models/` — a mesma ideia de lista fechada do backend.

- **Login.** `keycloak-js` (o oficial), fluxo de código com PKCE S256 no cliente público `soldout-web`. Ao abrir, o `check-sso` procura numa iframe escondida (`/silent-check-sso.html`) uma sessão já aberta no Keycloak, sem sair do site; se o Keycloak não responder em 5 s, o site abre deslogado. O token fica só na memória e é renovado quando faltam menos de 30 s. O interceptor manda o token só para `/api/`, a mesma origem. Guard por papel: o visitante vai ao login e volta para o mesmo endereço; quem está logado sem o papel vê `/sem-acesso`. A API confere tudo de novo (§9).
- **A iframe e o nginx.** O site inteiro manda `frame-ancestors 'none'`; só `/silent-check-sso.html` aceita ser emoldurado, e só pelo próprio site, com uma CSP só dele e sem cache. Como a CSP não deixa script inline, o `postMessage` mora num `.js` à parte.
- **Dados.** Leitura com `httpResource` (signals), escrita com `HttpClient`. O erro chega em Problem Details e aparece como o serviço escreveu; sem rede, ou um 5xx sem corpo, ganha uma mensagem do próprio site.
- **Mapa ao vivo.** O stream SSE abre antes do mapa carregar, e o que chega no meio é aplicado por cima. Depois de cada reconexão o mapa carrega de novo, porque o que mudou com o stream fora do ar não chega mais. Numa queda o navegador reconecta sozinho; se o gateway responder com erro (nenhuma instância viva), o `EventSource` desiste e o site abre outro em 3 s. Um assento escolhido que outra pessoa pegou sai da seleção com um aviso.
- **Mapa no teclado e no leitor de tela.** SVG com um `checkbox` por assento e uma parada de Tab só para o mapa inteiro: setas andam pelos assentos (de um setor para o outro também), Home e End vão às pontas da fileira, Espaço e Enter escolhem. As marcas dentro do assento (×, ponto, ✓) dizem o mesmo que a cor.
- **Reserva.** A chave de idempotência muda quando a escolha muda; a mesma escolha mandada de novo (resposta perdida) devolve a mesma reserva. O visitante que tenta reservar vai ao login com os assentos guardados na aba (`sessionStorage`) e volta com eles escolhidos.
- **Fila virtual.** Em evento com fila e sem passe, o mapa aparece ao vivo, mas escolher assento pede para entrar na fila. A sala de espera mostra a posição (numa região `role=status`, que o leitor de tela anuncia quando muda), quantos estão na frente, o tempo estimado e quanto a fila já andou, e pergunta de novo quando a resposta manda. Resposta perdida não tira ninguém do lugar: a tela tenta de novo em 5 s, e um 404 (fora da fila) a faz entrar de novo. Na vez do cliente, o passe vai para a aba (`sessionStorage`, até vencer) e a tela volta ao mapa com o tempo do passe correndo; a reserva manda o `X-Queue-Pass`. Passe recusado ou vencido sai da aba, e a tela oferece a fila de novo.
- **Inteira ou meia.** O `GET /holds/{id}` traz, para cada assento, o preço como inteira e como meia, calculado pelas mesmas regras que fecham o pedido; o checkout só soma o que o booking mandou.
- **Status do pedido.** A tela pergunta de novo a cada 2 s enquanto o pedido espera o banco (ou o estorno) e para quando ele fecha. O pagamento aparece um instante depois do pedido, porque chega pelo Kafka; até lá, "Gerando o Pix…".
- **App do banco.** `/banco/:chargeId` faz o papel do celular de quem paga: outra cara, sem a barra da loja e sem login, como o QR de um Pix de verdade. Pagar ali faz o simulador chamar o webhook, como um Pix real.
- **Portaria.** O aparelho guarda o evento e o nome do portão (`localStorage`, pela mesma classe que fica quieta quando o navegador bloqueia o armazenamento), e no dia seguinte a tela já abre lendo; se o evento saiu da lista, ela pede outro. A câmera traseira abre com `getUserMedia` e, a cada 150 ms, um quadro reduzido a 720 px passa pelo jsQR, no próprio thread (o leitor só carrega nesta rota, uns 32 kB comprimidos). O mesmo QR parado na frente da câmera vale uma leitura só: ele só é lido de novo depois de sumir por 3 s, e uma resposta perdida libera a leitura na hora. A resposta ocupa o topo, verde ou vermelha, com a marca e as palavras dizendo o mesmo que a cor, numa região `role=status`, e o celular vibra (curto no VÁLIDO, duas vezes no resto). Um leitor USB digita o código e aperta Enter no campo de código, que também serve quando a câmera não lê; sem câmera ou sem permissão, a tela diz o motivo e o campo continua lá. A câmera só abre em contexto seguro (https ou `localhost`), e o nginx só a libera para o próprio site (`Permissions-Policy: camera=(self)`). Para usar a câmera do celular com a stack do PC, `adb reverse tcp:8040 tcp:8040` faz o celular abrir http://localhost:8040, e o login continua valendo porque o emissor é o mesmo.
- **Painel de vendas.** Indicadores (ingressos vendidos, receita, taxas, pedidos pagos), a ocupação do local numa barra segmentada (vendidos, reservados, livres) e uma tabela por setor que também é a versão em texto do gráfico. As cores são uma rampa azul de um tom só, conferida contra o fundo do card. O painel pergunta de novo a cada mudança de assento no stream, no máximo duas vezes por segundo; logo depois de publicar o booking ainda não conhece a venda (404), e o painel tenta de novo a cada 2 s.

## 12. Observabilidade

- Micrometer Tracing com a ponte para o OpenTelemetry (`spring-boot-starter-opentelemetry`) e OTLP para o `grafana/otel-lgtm` (Grafana, Tempo, Prometheus e Loki num container só). Tudo vem junto no perfil `observability`: `COMPOSE_PROFILES=observability` sobe o container e, pelo `SPRING_PROFILES_ACTIVE` que o compose passa a cada serviço, liga o envio de traces, métricas e logs. Sem o perfil nada sai do serviço.
- Amostragem de 100%: a demonstração segue um clique só. Ficam de fora as rodadas dos jobs, os filtros de segurança, os comandos do Redis (a fila chama o Redis a cada segundo), o actuator e os health checks que o gateway faz no booking.
- **Um clique, um trace.** O gateway passa o trace ao serviço no cabeçalho `traceparent`. A outbox guarda o `traceparent` de quem escreveu a mensagem, e o relay, que roda num job, faz o envio dentro dele: a observação do `KafkaTemplate` põe o cabeçalho e a dos listeners continua o trace do outro lado. O pagamento guarda o trace no pagamento, para a nova tentativa do job de cobrança entrar nele; o banco guarda o trace na cobrança e na entrega do webhook, para o webhook ir no trace da compra mesmo quando é o job do cartão que aprova ou quando sai atrasado ou repetido.
- Métricas de negócio no booking: `soldout.holds` (`result`: created, refused), `soldout.orders` (`status`: cada status a que o pedido chega), `soldout.waiting_room.size` (as duas instâncias medem a mesma fila; o painel usa o máximo) e `soldout.checkins` (`result`: valid, already_used, invalid). Os contadores nascem zerados, para o primeiro evento já aparecer no painel. No pagamento, `soldout.bank.circuit` (`state`); no banco, `soldout.bank.chaos`. E `http.server.requests` e `http.client.requests` com histograma, para os percentis.
- O `service.instance.id` é o `hostname` do container: as duas instâncias do booking mandam séries separadas.
- O painel **Esgotado** (`infra/grafana/dashboards/esgotado.json`) é provisionado e é a página inicial do Grafana, em `localhost:3040`, que escuta só neste PC porque o acesso anônimo do otel-lgtm é de admin. O tema é o claro.
- Logs com `traceId` e `spanId` em cada linha do console (padrão do Spring Boot), e o appender do OpenTelemetry (`logback-spring.xml`) manda cada linha ao Loki com o trace. Nunca dado pessoal: os logs citam ids de pedido, evento e cobrança, nunca nome, e-mail ou cartão.

## 13. Infra

- `docker compose up -d --build` sobe Postgres 17 (um banco e um usuário por serviço + Keycloak), Redis, Kafka (KRaft, um broker), Keycloak, os serviços (booking ×2), o gateway e o front na porta 8040.
- Memória: cada JVM com `-XX:MaxRAMPercentage` e limite no compose; Kafka com heap de 512 MB.
- Os tópicos são criados pelos próprios serviços (`NewTopic`, 3 partições), com `auto.create.topics.enable=false`.
- Cada serviço tem o próprio `Dockerfile`; o contexto de build é a raiz (o `pom.xml` pai e o `architecture-rules` entram no build), com cache do Maven entre os builds.
