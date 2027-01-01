# Esgotado

[![CI](https://github.com/jxxErick/esgotado-app/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/jxxErick/esgotado-app/actions/workflows/ci.yml)

> Venda de ingressos que aguenta a abertura das vendas: **fila virtual justa**, **mapa de assentos ao vivo** e **nenhum lugar vendido duas vezes**, nem com milhares de pessoas clicando no mesmo segundo.

**Status:** todos os marcos prontos. O último, a prova de carga (Marco 9, 18/12/2026), abriu as vendas para 5 mil compradores disputando 500 assentos, nas duas travas, com e sem fila virtual, e a auditoria não achou nenhum assento vendido duas vezes ([números](#prova-de-carga)). Antes vieram o catálogo (Marco 1), a reserva com mapa ao vivo (Marco 2), o pagamento com saga (Marco 3), o gateway com login e duas instâncias do booking (Marco 4), o site (Marco 5), a fila virtual (Marco 6), a portaria (Marco 7) e o modo caos com traces, métricas e logs (Marco 8). O que ficou para depois está no [backlog do plano](docs/03-todo.md#backlog-c).

**Stack:** Java 21 (roda no JRE 25) · Spring Boot 4.2 · Spring Cloud Gateway 5 · Kafka 4 (KRaft) · PostgreSQL 17 · Redis 8 · Keycloak 26 · Angular 22 · Docker Compose (porta 8040).

## Arquitetura

```
navegador (Angular) ──► :8040 nginx ──► /auth ──► Keycloak (OIDC)
                                    └─► /api  ──► gateway ──┬─► catalog-service   (eventos, locais, preços)
                                                            ├─► booking-service ×2 (fila, holds, pedidos, ingressos)
                                                            ├─► payment-service   (cobranças, webhooks, estornos) ──► psp-simulator
                                                            └─► psp-simulator     (só o "app do banco" e o modo caos)

catalog_db · booking_db · payment_db (um banco e um usuário por serviço) ── Kafka entre os serviços ── Redis
```

- **Três microsserviços de domínio**, cada um com o seu banco, a sua imagem e os seus testes. Eles nunca leem a tabela um do outro: conversam por Kafka, com outbox e inbox. Por que três, e por que estes: [ADR 0001](docs/adr/0001-three-microservices.md).
- **As mensagens têm contrato:** o módulo `message-contracts` guarda um JSON Schema com exemplo para cada uma das 8, e só entra nos testes. Quem publica confere o JSON que sai do service; quem lê recebe o exemplo pelo listener e confere que nenhum campo se perdeu. Renomear um campo de um lado só quebra o build, e não a compra ([ADR 0005](docs/adr/0005-message-contracts.md)).
- O **booking roda com duas instâncias** de propósito: toda trava precisa funcionar entre processos.
- **Os ingressos também vão por e-mail**, sem a compra esperar por ele: a confirmação do pedido só põe o e-mail na fila, um job manda depois, sem transação aberta, e o que o servidor não aceitou é tentado de novo por umas 5 horas ([design §7.7](docs/02-design.md#77-e-mail-com-os-ingressos)).
- O **gateway** é a única porta da API: confere o token (e cada serviço confere de novo), limita as reservas e a fila por usuário e reparte o booking entre as duas instâncias. O webhook do banco, a criação de cobrança, o cancelamento e o estorno só existem na rede interna.

## Pastas

Dentro de cada serviço não existe pasta de módulo: na raiz do pacote ficam só as camadas, e cada uma guarda **todas** as classes daquele tipo ([ADR 0002](docs/adr/0002-layers-at-service-root.md)).

```
booking-service/src/main/java/br/dev/erick/soldout/booking/
├── BookingServiceApplication.java
├── controller/   listener/   service/   repository/   client/
├── model/        dto/        config/    exception/
```

O módulo `architecture-rules` transforma isso em regra: classe fora de uma camada, subpasta fora de `service/`, service falando com Kafka ou JDBC direto, controller devolvendo entidade, DTO que não é `record`… o `mvn verify` fica vermelho. As regras têm testes próprios, com um serviço de exemplo certo e outro errado ([§2 dos padrões](docs/04-code-standards.md#2-regras-que-o-build-confere)).

## Como rodar

Precisa do Docker.

```bash
cp .env.example .env          # valores de demonstração para rodar neste PC
docker compose up -d --build
```

Abra http://localhost:8040. O Keycloak fica em http://localhost:8040/auth e já vem com o realm `soldout` e três usuários de demonstração, cuja senha é a `DEMO_PASSWORD` do `.env`:

| Usuário | Papéis |
|---|---|
| `cliente` | customer |
| `organizador` | customer, organizer, admin |
| `portaria` | customer, gate |

Quem cria a conta pela tela de login já entra como `customer`.

Os e-mails com os ingressos caem no [Mailpit](https://github.com/axllent/mailpit), uma caixa de entrada que vem na stack e não entrega nada para fora: http://localhost:8041, só neste PC. Só recebe quem tem o endereço confirmado no Keycloak, como os usuários de demonstração; a conta criada pela tela de login não tem, e encontra os ingressos só no site. Para mandar de verdade, aponte as `MAIL_*` do `.env` para o seu servidor.

Quem já tinha um `.env` de antes do Marco 6 precisa copiar a linha `QUEUE_PASS_SECRET` do `.env.example`: sem ela o compose não sobe.

Quem já tinha a stack no ar antes de 27/12/2026 roda isto uma vez, nesta ordem:

```bash
docker compose up -d --no-deps keycloak   # o contêiner passa a ver a pasta do tema de login
node scripts/add-mobile-client.mjs        # o realm passa a ter o cliente do app e o tema
```

O Keycloak só lê o `infra/keycloak/realm-soldout.json` enquanto o realm não existe. Sem o cliente `soldout-mobile` a página de login do app não abre; sem o tema ela fica com a cara padrão do Keycloak e escurece num celular em modo escuro.

## O que já funciona

**O site** (http://localhost:8040), com cara de mural de cartazes: títulos em [Archivo](https://fonts.google.com/specimen/Archivo) bem condensada (SIL OFL) sobre papel claro, uma só tinta forte (vermelhão) para a próxima ação, e cada evento e cada ingresso com o canhoto picotado (a data na vitrine, o QR em Meus ingressos). As páginas de entrar e de criar conta são as do Keycloak com a mesma cara, por um tema só de CSS que fica em `infra/keycloak/themes/soldout`. A tela do banco simulado mantém o visual próprio de outro app.

| Tela | Endereço | Quem |
|---|---|---|
| Vitrine com busca por texto, categoria e cidade | `/` | qualquer um |
| Evento com o mapa de assentos ao vivo: livre, reservado, vendido e o que é seu | `/eventos/:id` | qualquer um (reservar: cliente) |
| Sala de espera do evento com fila: a posição andando em lotes, quantos estão na frente e o tempo estimado | `/eventos/:id/fila` | cliente |
| Pagamento: inteira ou meia em cada assento, cupom de desconto, Pix ou cartão, com o tempo da reserva correndo | `/checkout/:holdId` | cliente |
| Pedido: QR do Pix, copia e cola e o status mudando sozinho | `/pedidos/:id` | cliente |
| "App do banco" simulado, que paga o Pix | `/banco/:chargeId` | quem tem o Pix |
| Meus ingressos, cada um com o QR para a portaria | `/ingressos` | cliente |
| Organizador: locais, eventos, preços, publicar, o painel de vendas ao vivo e os cupons de desconto | `/organizador` | organizador |
| Portaria: o evento e o nome do portão, a câmera (ou um leitor USB) e a resposta grande, VÁLIDO, JÁ USADO ou INVÁLIDO | `/portaria` | portaria |
| Modo caos do banco: lentidão, falhas, webhook duplicado ou atrasado e recusa de cartão | `/admin/caos` | admin |

Para comprar: entre como `cliente`, abra um evento, toque nos assentos livres e reserve; no pagamento escolha inteira ou meia e Pix (e aplique um cupom, se tiver um), e na tela do pedido use **Pagar no app do banco (simulado)**, que abre o banco em outra aba. Pago o Pix, o pedido confirma sozinho, os ingressos aparecem em **Meus ingressos** e o e-mail com eles chega no Mailpit. Em evento com o selo **Fila virtual**, o mapa pede para entrar na fila antes: a sala de espera mostra a posição andando e, na sua vez, devolve você ao mapa com o tempo do passe correndo. Para vender: entre como `organizador`, cadastre um local em **Meus locais**, crie o evento, salve os preços e publique; o painel do evento mostra cada reserva e cada venda na hora, e logo abaixo dá para criar cupons de desconto. Para conferir na entrada: entre como `portaria`, abra **Portaria**, escolha o evento e dê um nome ao portão (o aparelho lembra os dois), ligue a câmera e aponte para o QR de **Meus ingressos**.

A câmera só abre com o site em https ou em `localhost`. Para usar a do celular com a stack deste PC, ligue o celular no USB com a depuração ativada e rode `adb reverse tcp:8040 tcp:8040`: o celular abre http://localhost:8040/portaria como se fosse o PC, e o login funciona porque o endereço é o mesmo.

O site é Angular 22 (standalone, zoneless, signals), feito para teclado e leitor de tela (o mapa é um grupo de `checkbox` com setas para andar) e legível num celular de 360 px.

**Catálogo** (`/api/catalog`):

| O quê | Rota | Quem |
|---|---|---|
| Cadastrar um local com setores; os assentos nascem numerados (A1, A2… Z, AA…), até 5.000 | `POST /venues` | organizador |
| Criar o evento em rascunho, com limite de assentos por pedido e fila virtual | `POST /events` | organizador |
| Definir o preço de cada setor | `PUT /events/{id}/prices` | organizador |
| Publicar: confere os preços e manda o mapa de assentos ao Kafka pela outbox | `POST /events/{id}/publish` | organizador |
| Vitrine com busca por texto, categoria e cidade, sem ligar para acento | `GET /events?q=&category=&city=` | qualquer um |

Para ver o `EventPublished` chegar no Kafka:

```bash
docker compose exec kafka /opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server localhost:9092 \
  --topic catalog.events --from-beginning --property print.headers=true
```

**Reserva** (`/api/booking`):

| O quê | Rota | Quem |
|---|---|---|
| Mapa de assentos do evento à venda, por setor, com quantos ainda sobram | `GET /events/{id}/seats` | qualquer um |
| Mapa ao vivo: cada assento que muda chega por SSE (evento `seats-changed`) | `GET /events/{id}/seats/stream` | qualquer um |
| Segurar assentos por 10 minutos, tudo ou nada; o mesmo `Idempotency-Key` devolve a mesma reserva; em evento com fila, só com o passe em `X-Queue-Pass` | `POST /holds` | cliente |
| Ver a reserva, com o preço de cada assento como inteira e como meia; com `?coupon=`, já com o desconto do cupom | `GET /holds/{id}` | cliente |
| Soltar os assentos | `DELETE /holds/{id}` | cliente |
| Painel de vendas: lugares vendidos, reservados e livres, e o que os pedidos pagos renderam, por setor | `GET /events/{id}/sales` | organizador do evento |
| Cupons do evento: criar (código, de 1% a 90% e quantos usos) e ver quantos usos cada um já teve | `POST /events/{id}/coupons`, `GET /events/{id}/coupons` | organizador do evento |
| Entrar na fila de um evento com fila virtual; entrar de novo mantém o lugar | `POST /waiting-room/{id}/join` | cliente |
| Posição, tempo estimado e quando perguntar de novo, ou o passe assinado | `GET /waiting-room/{id}` | cliente |

As duas instâncias usam a trava de assento escolhida no `.env`: `SEAT_LOCK=postgres` (o padrão) ou `redis`. As duas passam no mesmo teste de contrato, com 500 pedidos ao mesmo tempo no mesmo assento e um só vencedor. Reservas vencidas soltam os assentos sozinhas.

A fila mora no Redis e anda em lotes. As duas instâncias tentam admitir a cada segundo, mas uma trava que vive um intervalo do evento deixa só uma passar, e só uma vez por intervalo. Na sua vez, o cliente ganha um passe HMAC (evento, cliente e validade de 15 minutos) que qualquer instância confere sem perguntar ao Redis; o segredo é o `QUEUE_PASS_SECRET` do `.env`. Para ver a fila andar na stack que está no ar:

```bash
node scripts/check-waiting-room.mjs
```

Ele publica um evento que admite uma pessoa a cada 6 s, põe os três usuários de demonstração na fila, confere que a reserva sem passe, com o passe de outra pessoa ou com o de outro evento dá 403, e que o lote seguinte só sai depois do intervalo.

Para ver o mapa mudar ao vivo enquanto alguém segura e solta assentos:

```bash
curl -N http://localhost:8040/api/booking/events/<id-do-evento>/seats/stream
```

**Pedido e pagamento** (`/api/booking`, `/api/payments` e o "app do banco" em `/api/psp`):

| O quê | Rota | Quem |
|---|---|---|
| Fechar o pedido a partir da reserva: inteira ou meia em cada assento, o cupom (se houver) e mais 10% de taxa | `POST /api/booking/orders` | cliente |
| Meus pedidos, ou um deles com o status | `GET /api/booking/orders`, `GET /api/booking/orders/{id}` | cliente |
| Status do pagamento e o Pix copia e cola (BR Code, com CRC) | `GET /api/payments/orders/{orderId}` | cliente |
| Ver a cobrança e "pagar no app do banco" | `GET /api/psp/charges/{id}`, `POST /api/psp/charges/{id}/pay` | qualquer um |
| Meus ingressos, cada um com o QR assinado em Ed25519 | `GET /api/booking/tickets` | cliente |

O cupom tira a sua porcentagem do preço de cada ingresso, inteira ou meia, antes da taxa. Cada pedido gasta um uso, e dois pedidos disputando o último não levam os dois: um deles ouve que o cupom acabou. O pedido que vence ou tem o cartão recusado devolve o uso ([design §7.6](docs/02-design.md#76-preço-e-cupom)). Para conferir na stack que está no ar:

```bash
node scripts/check-coupon.mjs
```

Ele publica um evento, cria como `organizador` um cupom de 10% com um uso só e confere que o cliente não cria cupom, que o código repetido e o desconto acima de 90% são recusados, que a reserva com o cupom mostra a inteira de 60 por 54,00 + 5,40 de taxa sem gastar nada e que o pedido pago leva o uso. Depois, a reserva e o pedido seguintes ouvem que o cupom acabou, e nada muda.

O pagamento chama o banco fora de qualquer transação, com timeout, retry e circuit breaker; a cobrança que o banco não aceitou volta a ser tentada com pausas cada vez maiores, até 60 s, enquanto o pedido não vence. O webhook do banco chega assinado com HMAC e vale uma vez só. O pedido que vence devolve os assentos e cancela a cobrança; se o dinheiro chegar mesmo assim, ele volta sozinho num estorno. O banco aprova o cartão sozinho em um segundo; com `PSP_CARD_DECLINE_RATE` no `.env`, ele passa a recusar uma parte.

Para comprar de ponta a ponta na stack que está no ar:

```bash
node scripts/smoke-purchase.mjs
```

Ele cria um evento, compra no Pix e no cartão e confere os ingressos, também os do e-mail que chega no Mailpit. Com `HOLD_DURATION=30s` no `.env` (e o booking recriado com `docker compose up -d`), também vê um pedido vencer e um pagamento atrasado virar estorno; essa parte para e sobe o `payment-service`.

**Portaria** (`/api/booking`):

| O quê | Rota | Quem |
|---|---|---|
| Eventos que a portaria pode conferir: os que começaram até 12 h atrás e os próximos | `GET /check-ins/events` | portaria |
| Ler o QR: VÁLIDO (assento e tipo), JÁ USADO (quando e por qual portão entrou) ou INVÁLIDO (o motivo e, se for de outro evento, qual) | `POST /check-ins` | portaria |

A assinatura Ed25519 do QR é conferida antes de tudo, e a entrada é um `UPDATE` condicional (`where status = 'VALID'`): quando dois portões leem o mesmo ingresso no mesmo instante, o Postgres deixa um só mudar a linha, e o outro responde JÁ USADO com a hora e o portão de quem entrou. Para conferir na stack que está no ar:

```bash
node scripts/check-gate.mjs
```

Ele publica um show para daqui a 2 horas e outro para daqui a um mês, compra ingressos como `cliente` e lê cada um em dois portões ao mesmo tempo, pelo gateway que reparte entre as duas instâncias do booking: sempre um VÁLIDO e um JÁ USADO. Depois confere a terceira leitura, um QR alterado, um ingresso de outra noite (INVÁLIDO hoje, VÁLIDO na noite dele) e que só a portaria lê ingressos.

**Gateway** (tudo em `/api`):

- Rota privada sem token, ou com token vencido, falso ou de outro emissor, para no gateway com 401; o modo caos do banco é só de `admin`; o que o gateway não conhece dá 404, inclusive as rotas internas do pagamento e do banco. Tudo em Problem Details, como os serviços.
- Reservas (`POST /holds`) e fila (`/waiting-room/**`) aceitam 5 pedidos por segundo por usuário, com rajadas de até 10, contados no Redis; o excesso recebe 429 com `Retry-After`. `RATE_LIMIT_PER_SECOND` e `RATE_LIMIT_BURST` no `.env` mudam os números.
- O booking roda em rodízio entre as duas instâncias. A que não está pronta sai da roda pelo health check, e até ele perceber, a conexão que não abre vai para a outra instância.
- Cada serviço tem uma tabela com todas as suas rotas e os papéis que podem chamá-las, conferida contra todos os papéis e sem token; rota nova sem linha na tabela quebra o build.

Para conferir tudo isso na stack que está no ar:

```bash
node scripts/check-gateway.mjs
```

Ele testa as barreiras do gateway, abre dois mapas ao vivo (um em cada instância) e vê os dois receberem a mesma reserva, solta 16 reservas ao mesmo tempo no mesmo assento (uma só ganha), estoura o limite de um usuário e derruba cada instância do booking por vez enquanto o site segue respondendo; essa parte para e sobe o `booking-service-1` e o `booking-service-2`.

**Modo caos** (`/admin/caos` no site, `GET`/`PUT /api/psp/chaos`, só `admin`):

O banco simulado pode responder devagar, falhar uma parte das chamadas ou todas (503), mandar cada webhook duas vezes, atrasar os webhooks e recusar uma parte dos cartões. O pagamento segura com timeout de 3 s, retry com pausas crescentes e circuit breaker, e a cobrança que não passou volta a ser tentada enquanto o pedido não vence; o webhook repetido vale uma vez só, e o pagamento que chega depois do prazo vira estorno. Para conferir na stack que está no ar:

```bash
node scripts/check-chaos.mjs
```

Ele confere que só o `admin` mexe no caos e compra com o banco mais lento que o timeout, com o banco fora do ar até o circuito abrir (e fechar de novo quando ele volta), com 30% das chamadas falhando, com webhooks em dobro e com todos os cartões recusados (os assentos voltam ao mapa). Com o booking subido com `HOLD_DURATION=2m`, também atrasa o webhook para além do prazo e vê o pedido vencer e o dinheiro voltar num estorno. No fim o banco volta ao normal, mesmo se algo falhar.

**Traces, métricas e logs** (perfil `observability`):

```bash
COMPOSE_PROFILES=observability docker compose up -d --build
```

(ou descomente `COMPOSE_PROFILES=observability` no `.env`). Sobe o [`grafana/otel-lgtm`](https://github.com/grafana/docker-otel-lgtm), com Grafana, Tempo, Prometheus e Loki num container só, e liga nos cinco serviços o envio por OpenTelemetry. O Grafana abre em http://localhost:3040 (só neste PC, sem login) direto no painel **Esgotado**: fila virtual, reservas, pedidos por status, check-ins, o modo caos e o circuito do banco, tempo de resposta e erros de cada serviço, as compras recentes e os avisos dos logs.

Um clique em "comprar" é um trace só, do gateway ao banco e de volta: o pedido grava a mensagem na outbox junto com o trace que a escreveu, e o relay manda pelo Kafka nesse mesmo trace; o pagamento chama o banco, o banco guarda o trace na cobrança e manda o webhook nele, até quando é o job do cartão que aprova, e a confirmação volta pelo Kafka até o booking emitir os ingressos e avisar o mapa ao vivo. As novas tentativas de cobrança entram no trace do pedido que as pediu. No Pix, pagar é outro clique, no "app do banco", e ele vira o próprio trace, do banco até os ingressos. Cada linha de log vai ao Loki com o trace e o span, e no console também aparece o `traceId`; nenhum log leva dado pessoal.

![Uma compra no cartão num trace só, no Tempo: gateway, booking, Kafka, pagamento, banco, o webhook do job do cartão e a confirmação de volta ao booking](docs/img/trace-compra-cartao.png)

## Prova de carga

5 mil compradores disputam 500 assentos e clicam todos no mesmo segundo, nas duas travas, com e sem a fila virtual. O k6 roda dentro do Docker e passa pelo nginx, como o navegador. No fim, a auditoria (`load-tests/audit.sql`) procura assento em dobro no banco inteiro.

```bash
node scripts/load-test.mjs postgres          # trava no Postgres, sem fila
node scripts/load-test.mjs redis --fila      # trava no Redis, com a fila virtual (100 compradores a cada 2 s)
```

Na primeira vez, o script cria as 5 mil contas no Keycloak. Cada rodada leva uns 7 minutos, devolve o booking à trava de antes e guarda o relatório em `load-tests/results/`.

Resultado de 18/12/2026, antes do e-mail com os ingressos, com tudo num PC só (Ryzen 7 5700X, 16 GB): a stack inteira e o k6 com os 5 mil usuários virtuais dividiam 16 CPUs e 7,7 GB do Docker.

| Cenário | Reserva: mediana / p95 | Assento já tomado (409) | "Muita gente" (503) | Respostas inesperadas | Assentos pagos | Assentos em dobro |
|---|---|---|---|---|---|---|
| Sem fila, trava no Postgres | 6,8 s / 14,4 s | 8.147 | 1.265 | 0 de 28.505 | 500 | 0 |
| Sem fila, trava no Redis | 6,5 s / 13,3 s | 8.175 | 1.671 | 0 de 28.958 | 500 | 0 |
| Com fila, trava no Postgres | 279 ms / 789 ms | 319 | 104 | 1 de 40.179 | 500 | 0 |
| Com fila, trava no Redis | 215 ms / 1,84 s | 663 | 9 | 0 de 40.075 | 500 | 0 |

- **Nenhum assento foi vendido duas vezes (RNF01).** Não aconteceu em nenhuma rodada, nas duas travas, nem nas que deram errado enquanto os problemas da prova eram achados. Em todas as rodadas acima, os 500 lugares foram vendidos e pagos.
- **O p95 de 300 ms para reservar (RNF02) não foi atingido nesta máquina.** Sem fila, a reserva leva segundos: cada instância do booking atende 32 pedidos por vez e deixa até 1.000 esperando, e quem passa disso ouve "muita gente" e tenta de novo. Nenhum pedido falhou de vez, e quem conseguiu lugar teve os ingressos uns 20 s depois do clique (mediana). Com a fila, metade das reservas sai em menos de 0,3 s, e quem comprou teve os ingressos de 12 a 15 s depois do clique, fila incluída (mediana), mas o p95 ainda fica em 789 ms e 1,84 s. Os 5 mil entram na fila no mesmo segundo, e nos primeiros 20 s das vendas, enquanto os primeiros lotes reservam, o GC para cada booking por 1 a 4 s somados, em pausas de até 1,4 s. Foi aí que de 9 a 104 pedidos ouviram "muita gente". A única resposta inesperada foi um reset de conexão do nginx no segundo da abertura.
- **As duas travas empatam aqui.** A do Redis recusa quem perdeu antes do `UPDATE`, mas nesta máquina o gargalo da abertura é a CPU e a memória do booking, e a diferença entre as travas fica dentro da variação de uma rodada para outra.
- **O que a prova achou e mudou**, das portas locais do nginx ao heap do booking, está no [design (§14)](docs/02-design.md#14-prova-de-carga).

![Mapa de assentos ao vivo numa abertura sem fila: os 500 lugares passam de livres a reservados em poucos segundos e ficam todos vendidos em meio minuto](docs/img/mapa-abertura.png)

*Uma abertura sem fila no mapa ao vivo, em velocidade 2x: os lugares ficam reservados (amarelo) em poucos segundos e vendidos (cinza) conforme os pagamentos chegam. O Chrome que gravou dividia a máquina com a prova, por isso o mapa anda aos saltos.*

## Desenvolvimento

```bash
mvn verify                      # todos os módulos: testes, ArchUnit, Spotless e JaCoCo (precisa do Docker para o Testcontainers)
mvn spotless:apply              # formata o Java
cd frontend && npm ci && npm start   # Angular em http://localhost:4200, com /api e /auth indo para a stack do Docker
cd frontend && npx ng test --watch=false   # testes do site (Vitest)
cd mobile && fvm flutter test   # testes do app de celular; antes, prepare o projeto como diz o mobile/README.md
mvn -pl services/booking-service -am test-compile org.pitest:pitest-maven:mutationCoverage -Djacoco.skip=true   # testes de mutação do booking (sem Docker); payment-service para o pagamento
```

**Testes de mutação.** O PIT muda o código das regras de preço e das máquinas de estado (pedido, reserva, cupom, pagamento e estorno), um pedacinho por vez, e confere se algum teste unitário percebe cada mudança. Os dois serviços estão em 100%: os 91 mutantes do booking e os 97 do pagamento morrem, e o workflow `mutation.yml` roda de novo quando essas classes ou os testes delas mudam. Chegar lá achou testes que faltavam (a tabela inteira de status do pedido e do pagamento, o estorno, que não tinha teste) e três trechos que não mudavam nada, que saíram do código: o atalho do cupom de 0% e duas checagens repetidas do pagamento. O relatório fica em `services/<serviço>/target/pit-reports/index.html`.

## Documentação

- [Ideia](docs/00-idea.md) · [Requisitos](docs/01-requirements.md) · [Design](docs/02-design.md) · [Plano](docs/03-todo.md) · [Padrões de código](docs/04-code-standards.md)
- Decisões: [três microsserviços](docs/adr/0001-three-microservices.md) · [camadas na raiz do serviço](docs/adr/0002-layers-at-service-root.md) · [Kafka com outbox e inbox](docs/adr/0003-kafka-outbox-inbox.md) · [duas travas de assento](docs/adr/0004-two-seat-locks.md) · [contratos das mensagens](docs/adr/0005-message-contracts.md)
- **App de celular (iPhone e Android, em Flutter), em construção.** Já mostra os eventos: a lista com busca, categoria e cidade, a página de cada um com os lugares livres mudando ao vivo, e a última lista guardada para quando não há internet. Entra na mesma conta do site, pela página do Keycloak, e continua dentro no dia seguinte. Os assentos se escolhem num mapa de até 5.000 lugares que muda ao vivo, ou numa lista, e ficam reservados pelo app. O pagamento é ali mesmo, com Pix ou cartão, meia e cupom, e se o app fechar no meio a compra continua de onde estava. Os ingressos ficam guardados no celular, cifrados, e abrem com o QR em modo avião. Em evento com fila, a pessoa fecha o app e guarda o celular: ele toca na hora da vez, mesmo sem internet, e o toque abre os assentos. No dia do evento, toca de novo, com o ingresso a um toque. Quem trabalha na portaria ganha uma aba a mais: a câmera lê o QR, e a resposta ocupa metade da tela, com cor, palavra e vibração, para quem está olhando para as pessoas. Falta o acabamento. O CI compila nos dois sistemas, faz a compra inteira em cada um, da fila ao ingresso e recomeçando o app do zero no meio dela, abre os ingressos sem internet, lê um deles na portaria e fotografa as telas. [Como rodar](mobile/README.md) · [Ideia](docs/mobile/00-idea.md) · [Requisitos](docs/mobile/01-requirements.md) · [Visual](docs/mobile/DESIGN.md) · [Telas](docs/mobile/02-screens.md) · [Arquitetura](docs/mobile/03-architecture.md) · [Padrões de código](docs/mobile/04-code-standards.md) · [Plano](docs/mobile/05-todo.md)
- Decisões do app: [Flutter, neste repositório](docs/adr/0006-flutter-app-in-this-repository.md) · [as camadas oficiais do Flutter](docs/adr/0007-official-flutter-layers.md) · [ingresso sem internet](docs/adr/0008-offline-tickets.md) · [aviso da vez agendado no aparelho](docs/adr/0009-local-turn-notice.md)
