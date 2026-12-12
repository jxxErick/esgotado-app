# Esgotado

[![CI](https://github.com/jxxErick/esgotado-app/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/jxxErick/esgotado-app/actions/workflows/ci.yml)

> Venda de ingressos que aguenta a abertura das vendas: **fila virtual justa**, **mapa de assentos ao vivo** e **nenhum lugar vendido duas vezes**, nem com milhares de pessoas clicando no mesmo segundo.

**Status:** Marco 2 (reserva) pronto em 11/12/2026: o evento publicado vira venda no booking, o cliente segura assentos por 10 minutos (tudo ou nada) e o mapa muda ao vivo por SSE nas duas instâncias. O catálogo do Marco 1 já cadastra, publica e busca. Os próximos marcos estão no [plano](docs/03-todo.md).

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
- O **booking roda com duas instâncias** de propósito: toda trava precisa funcionar entre processos.
- O **gateway** é a única porta da API. O webhook do banco, a criação de cobrança, o cancelamento e o estorno só existem na rede interna.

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

## O que já funciona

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
| Segurar assentos por 10 minutos, tudo ou nada; o mesmo `Idempotency-Key` devolve a mesma reserva | `POST /holds` | cliente |
| Ver a reserva | `GET /holds/{id}` | cliente |
| Soltar os assentos | `DELETE /holds/{id}` | cliente |

As duas instâncias usam a trava de assento escolhida no `.env`: `SEAT_LOCK=postgres` (o padrão) ou `redis`. As duas passam no mesmo teste de contrato, com 500 pedidos ao mesmo tempo no mesmo assento e um só vencedor. Reservas vencidas soltam os assentos sozinhas.

Para ver o mapa mudar ao vivo enquanto alguém segura e solta assentos:

```bash
curl -N http://localhost:8040/api/booking/events/<id-do-evento>/seats/stream
```

## Desenvolvimento

```bash
mvn verify                      # todos os módulos: testes, ArchUnit, Spotless e JaCoCo (precisa do Docker para o Testcontainers)
mvn spotless:apply              # formata o Java
cd frontend && npm ci && npm start   # Angular em http://localhost:4200, com /api e /auth indo para a stack do Docker
```

## Documentação

- [Ideia](docs/00-idea.md) · [Requisitos](docs/01-requirements.md) · [Design](docs/02-design.md) · [Plano](docs/03-todo.md) · [Padrões de código](docs/04-code-standards.md)
- Decisões: [três microsserviços](docs/adr/0001-three-microservices.md) · [camadas na raiz do serviço](docs/adr/0002-layers-at-service-root.md) · [Kafka com outbox e inbox](docs/adr/0003-kafka-outbox-inbox.md) · [duas travas de assento](docs/adr/0004-two-seat-locks.md)
