# Esgotado — Plano de tarefas

> **Versão:** 0.1 · **Data:** 10/12/2026
> **Base:** [01-requirements.md](01-requirements.md) · [02-design.md](02-design.md) · [04-code-standards.md](04-code-standards.md)
>
> Legenda: `[ ]` a fazer · `[~]` em andamento · `[x]` feito · **(RFxx)** = requisito atendido
> Cada marco termina com algo **usável** e com `mvn verify` verde. Commits na branch `develop` (padrão do repositório), um por passo relevante, com push a cada marco.

---

## Marco 0 — Fundação
*Pronto quando:* `mvn verify` passa com as regras de arquitetura nos 5 apps, `docker compose up -d --build` sobe tudo, `http://localhost:8040` abre o site vazio e o CI fica verde.

- [x] **T0.1** Repo **público** `esgotado-app` com a branch `develop` como padrão, `.gitignore`, `.gitattributes`, `.editorconfig`, `.env.example` e README inicial
- [x] **T0.2** Maven multi-módulo: `pom.xml` pai (Spring Boot 4.2.0, Spring Cloud 2026.0.0, Java 21), Maven Wrapper, Spotless e JaCoCo
- [x] **T0.3** `architecture-rules`: as regras do [04 §2](04-code-standards.md#2-regras-que-o-build-confere) em ArchUnit, com testes das próprias regras usando classes de exemplo certas e erradas **(RNF08)**
- [x] **T0.4** Esqueleto dos 5 apps (`gateway`, `catalog-service`, `booking-service`, `payment-service`, `psp-simulator`): só pastas de camada, health, `ApiExceptionHandler` com Problem Details em pt-BR, `ArchitectureTest` e teste de contexto
- [x] **T0.5** Infra no compose: Postgres 17 (um banco e um usuário por serviço + Keycloak), Redis, Kafka (KRaft) e Keycloak com o realm `soldout`, os papéis e os usuários de demonstração **(RNF09, RF29 parte)**
- [x] **T0.6** Segurança base nos serviços: resource server JWT (chaves pela rede interna, emissor público), papéis do `realm_access`, testes com JWT falso **(RNF07 parte)**
- [x] **T0.7** Um `Dockerfile` por app, gateway com as rotas, nginx do front com `/api` e `/auth` **(RNF11 parte)**
- [x] **T0.8** Front Angular 22 vazio: shell com topo e página inicial, build no Docker
- [x] **T0.9** CI no GitHub Actions (`mvn -B verify` + build do front) e Dependabot **(RNF10)**

## Marco 1 — Catálogo
*Pronto quando:* com o token do organizador, crio um local, um evento e os preços e publico; a vitrine pública lista o evento e a mensagem `EventPublished` chega ao Kafka.

- [x] **T1.1** Flyway V1 do catálogo (`venue`, `sector`, `seat`, `event`, `event_price`, `outbox_message`)
- [x] **T1.2** Locais: `POST`/`GET /venues` e geração dos assentos (`SeatLayoutService`: fileiras A…Z, AA…; até 5.000 assentos) **(RF01)**
- [x] **T1.3** Eventos: rascunho, preço por setor e regra de dono **(RF02, RF03, RF06)**
- [x] **T1.4** Publicar: confere os preços, `PUBLISHED` e outbox `EventPublished` com os assentos **(RF04)**
- [x] **T1.5** Outbox: `MessagePublisher` → `OutboxMessagePublisher`, `OutboxRelayService` (advisory lock), `KafkaMessageBrokerClient` e limpeza **(RNF03)**
- [x] **T1.6** Vitrine pública com busca por texto, categoria e cidade, e detalhe do evento **(RF05)**
- [x] **T1.7** Testes: unitários dos services, `@WebMvcTest` com papéis e integração com Postgres e Kafka reais (Testcontainers) lendo a mensagem do tópico

## Marco 2 — Reserva
*Pronto quando:* com o evento publicado, seguro assentos e vejo o mapa mudar; com 500 threads no mesmo assento, só uma vence, nas duas travas.

- [x] **T2.1** Flyway V1 do booking (`event_sale`, `event_seat`, `hold`, `processed_message`, `outbox_message`)
- [x] **T2.2** `EventPublishedListener` + inbox: cria a venda e o inventário (idempotente) **(RNF03)**
- [x] **T2.3** Mapa: `GET /events/{id}/seats` **(RF07)**
- [x] **T2.4** `SeatLockStrategy` com `PostgresSeatLockStrategy` e `RedisSeatLockStrategy` (Lua) + `SeatLockStrategyContract` (500 threads, sobreposição, soltar, vencer) **(RF11, RNF01)**
- [x] **T2.5** `HoldService`: tudo ou nada, máximo por pedido, um hold ativo por cliente, `Idempotency-Key`, soltar **(RF09, RF10)**
- [x] **T2.6** `HoldExpirationService` com `for update skip locked` **(RF10)**
- [x] **T2.7** `SeatsChanged` depois do commit, `SeatStatusListener` em todas as instâncias e SSE `GET /events/{id}/seats/stream` **(RF08)**

## Marco 3 — Pagamento e saga
*Pronto quando:* fecho o pedido, pago o Pix no "app do banco" e recebo os ingressos; deixo vencer e os assentos voltam; pago atrasado e o estorno acontece sozinho.

- [x] **T3.1** psp-simulator: cobranças Pix e cartão em memória, Pix copia e cola no padrão BR Code (CRC16), pagar, cancelar, estornar, vencer, webhooks assinados com retentativa **(RF13, RF14)**
- [x] **T3.2** booking: pedido com a cadeia de `PriceRule` (`HalfPriceRule`, `ServiceFeeRule`), um pedido por hold, outbox `OrderPlaced` **(RF12)**
- [x] **T3.3** payment: Flyway, `OrderEventsListener` (um listener para `order.events`, §4) + inbox, `PaymentMethodHandler` (Pix, cartão), `PspClient` com circuit breaker, retry e timeout, cobrança fora da transação e job de nova tentativa **(RF20, RNF04)**
- [x] **T3.4** payment: webhook com HMAC, timestamp e idempotência; máquina de estados; outbox `PaymentApproved`, `PaymentDeclined`, `PaymentRefunded` **(RF19)**
- [x] **T3.5** booking: `PaymentResultListener` — confirma (assentos `SOLD`, ingressos com QR assinado por `TicketSigner` Ed25519), cancela, ou pede estorno quando o pedido já venceu **(RF15, RF16, RF18, RF21)**
- [x] **T3.6** booking: vencimento do pedido + `OrderExpired`; payment cancela a cobrança **(RF17)**
- [x] **T3.7** payment: estorno (`RefundRequested` no `OrderEventsListener` + retentativa) → `PaymentRefunded` → pedido `REFUNDED` **(RF18)**
- [x] **T3.8** Script de fumaça que compra de ponta a ponta na stack do compose (`scripts/smoke-purchase.mjs`)

## Marco 4 — Gateway, login e 2 instâncias
*Pronto quando:* tudo passa pelo gateway com JWT, o rate limit devolve 429, o booking roda com 2 instâncias e a trava segura entre elas.

- [x] **T4.1** Gateway como resource server, rotas finais e bloqueios (webhook, `cancel`, `refunds`) **(RNF07)**
- [x] **T4.2** Rate limit por usuário com Redis em holds e na fila (429 em Problem Details)
- [x] **T4.3** Duas instâncias do booking com Spring Cloud LoadBalancer, health check e retry da conexão que não abre **(RNF05)**
- [x] **T4.4** Concorrência entre as instâncias conferida por script (`scripts/check-gateway.mjs`); SSE passando pelo gateway
- [x] **T4.5** Testes de papel em cada rota dos serviços (`RouteSecurityTest`)

## Marco 5 — Front
*Pronto quando:* faço a compra inteira pelo navegador (vitrine → mapa → checkout → Pix → ingressos) e o organizador cria e publica um evento pela tela.

- [x] **T5.1** Login OIDC com PKCE, guard por papel e interceptor do token **(RF29)**
- [x] **T5.2** Vitrine e página do evento **(RF05)**
- [x] **T5.3** Mapa de assentos em SVG ao vivo (livre, reservado, vendido, meu) **(RF07, RF08)**
- [x] **T5.4** Checkout com contagem regressiva, inteira ou meia, Pix ou cartão **(RF12)**
- [x] **T5.5** Pedido: QR do Pix, copia e cola, status ao vivo e "app do banco" simulado **(RF13)**
- [x] **T5.6** Meus ingressos com QR **(RF21)**
- [x] **T5.7** Organizador: locais, eventos, preços, publicar e painel de vendas **(RF27)**

## Marco 6 — Fila virtual
*Pronto quando:* num evento com fila, abro duas janelas, vejo as posições andando em lotes e só reservo com o passe.

- [x] **T6.1** `WaitingRoomRepository` (ZSET) e `WaitingRoomService`: entrar, posição e estimativa **(RF24)**
- [x] **T6.2** `AdmissionService` com lock no Redis e passe HMAC com validade **(RF25)**
- [x] **T6.3** Hold exige o passe em evento com fila **(RF26)**
- [x] **T6.4** Tela da sala de espera
- [x] **T6.5** Testes: ordem de chegada, lotes, passe vencido e passe de outro evento

## Marco 7 — Portaria
*Pronto quando:* leio o QR de um ingresso com a câmera do celular e vejo VÁLIDO; leio de novo e vejo JÁ USADO.

- [x] **T7.1** `TicketVerifier` e `POST /check-ins` com UPDATE condicional **(RF22)**
- [x] **T7.2** Teste com dois portões ao mesmo tempo **(RF23)**
- [x] **T7.3** Tela da portaria com a câmera e a resposta grande (verde, vermelho, "conferir documento" para meia)

## Marco 8 — Caos e observabilidade
*Pronto quando:* ligo o modo caos e as vendas continuam; um clique em "comprar" aparece como um trace só no Grafana.

- [x] **T8.1** Modo caos no simulador e tela de admin **(RF28)**
- [x] **T8.2** Testes de resiliência: banco fora do ar, webhook duplicado e webhook atrasado virando estorno **(RNF04)**
- [x] **T8.3** OpenTelemetry para o `otel-lgtm`, com o trace atravessando o Kafka **(RNF06)**
- [x] **T8.4** Métricas de negócio e painel provisionado no Grafana
- [x] **T8.5** Logs com `traceId`

## Marco 9 — Prova de carga
*Pronto quando:* o README mostra o k6 com 5 mil compradores para 500 assentos, nas duas travas, e a auditoria com zero duplicidade.

- [x] **T9.1** Auditoria: consulta que cruza assentos, holds e ingressos e acusa qualquer duplicidade **(RNF01)**
- [x] **T9.2** k6 "abertura de vendas": 5 mil usuários virtuais, 500 assentos, nas duas travas, com limites (thresholds) **(RNF02)**
- [x] **T9.3** k6 com a fila virtual ligada
- [x] **T9.4** README final: arquitetura, como rodar, números do k6, GIF do mapa enchendo e print do trace

## Backlog (C)

- Pista sem assento marcado (contador por setor)
- [x] Cupom de desconto (mais uma `PriceRule`): o organizador cria, o checkout aplica e cada pedido gasta um uso, que volta se o pedido não for pago **(RF30)**; ver o [design §7.6](02-design.md#76-preço-e-cupom)
- [x] E-mail com os ingressos: um QR para cada um, para o endereço confirmado do login, mandado por um job fora da compra e tentado de novo se o servidor falhar; na stack ele cai no Mailpit **(RF31)**; ver o [design §7.7](02-design.md#77-e-mail-com-os-ingressos)
- Confirmar o e-mail de quem cria a conta, pelo Keycloak com o Mailpit: hoje essa conta não recebe os ingressos por e-mail, só vê no site
- [x] Contratos de mensagem em JSON Schema conferidos nos testes de produtor e consumidor: módulo `message-contracts`, com as 8 mensagens conferidas dos dois lados ([ADR 0005](adr/0005-message-contracts.md), [design §4](02-design.md#4-mensagens))
- [~] App de celular para iPhone e Android, em Flutter, na pasta [`mobile/`](../mobile/README.md): as [specs](mobile/00-idea.md) e o [plano](mobile/05-todo.md) são próprios. Prontos a fundação, os eventos, o login, os assentos e o pagamento
- Deploy em Kubernetes com HPA no booking
- [x] Testes de mutação (PIT) nas regras de preço e nas máquinas de estado: 100% no booking e no pagamento, no CI quando essas classes mudam ([padrões §8](04-code-standards.md#8-testes))
