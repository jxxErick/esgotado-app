# ADR 0001 — Três microsserviços, um por contexto de negócio

**Status:** aceita · **Data:** 10/12/2026

## Contexto

O projeto é de portfólio e precisa mostrar microsserviços de verdade (pelo menos dois ou três), não um monólito dividido à força. Vender ingresso tem partes que mudam por motivos diferentes e aguentam cargas diferentes.

## Decisão

| Serviço | Por que é separado |
|---|---|
| `catalog-service` | Leitura pesada e escrita rara (o organizador publica uma vez). Pode ter cache e escalar para leitura |
| `booking-service` | Escrita disputada: é onde mora a consistência (fila, holds, pedidos, ingressos). Roda com 2 instâncias |
| `payment-service` | Fala com um sistema externo instável. Se o banco cair, a venda continua e o pagamento é refeito depois |

A fila virtual e a portaria ficam no booking porque dependem do inventário e do pedido de lá. O gateway e o simulador do banco são infraestrutura, não domínio.

## Consequências

- **Bom:** cada serviço escala e falha sozinho; cada um tem banco e deploy próprios; as fronteiras são fáceis de explicar.
- **Custo:** a consistência entre serviços é eventual e precisa de saga, outbox e inbox ([ADR 0003](0003-kafka-outbox-inbox.md)); tem mais infraestrutura para subir.
- **Regra:** se um serviço crescer demais, o caminho é dividir o serviço, não criar módulos dentro dele ([ADR 0002](0002-layers-at-service-root.md)).
