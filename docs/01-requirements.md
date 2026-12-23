# Esgotado — Requisitos

> **Versão:** 0.1 · **Data:** 10/12/2026
> **Base:** [00-idea.md](00-idea.md) · **Próximo:** [02-design.md](02-design.md)
>
> Prioridade: **M** = must (a v1 não sai sem), **S** = should, **C** = could (backlog).

---

## 1. Requisitos funcionais

### Catálogo (`catalog-service`)

| ID | Requisito | Prio |
|---|---|---|
| RF01 | O organizador cadastra um local com setores (nome, fileiras, assentos por fileira); o sistema gera os assentos (fileira A, B, C…; números 1…n). Limite de 5.000 assentos por local | M |
| RF02 | O organizador cria um evento em rascunho: título, descrição, categoria, local, data e hora, máximo de assentos por pedido e fila virtual (liga/desliga, tamanho do lote, intervalo entre lotes) | M |
| RF03 | O organizador define o preço de cada setor do evento; só publica quando todo setor tem preço | M |
| RF04 | Publicar o evento abre as vendas: o mapa de assentos com os preços chega ao booking pelo Kafka (`EventPublished`) | M |
| RF05 | Vitrine pública: eventos publicados com busca por texto, categoria e cidade; página do evento com local, setores, preços e data | M |
| RF06 | O organizador só vê e altera os próprios eventos e locais | M |

### Reserva (`booking-service`)

| ID | Requisito | Prio |
|---|---|---|
| RF07 | Mapa de assentos do evento com o status de cada um (livre, reservado, vendido) | M |
| RF08 | O mapa atualiza ao vivo (SSE) quando alguém reserva, solta ou compra | M |
| RF09 | O cliente segura de 1 até o máximo do evento por 10 minutos: **tudo ou nada**. Um hold ativo por cliente por evento. `Idempotency-Key` no pedido: repetir não cria outro hold | M |
| RF10 | O cliente pode soltar o hold antes de fechar o pedido; hold vencido é liberado sozinho | M |
| RF11 | Nenhum assento é reservado ou vendido para duas pessoas, mesmo com várias instâncias do booking | M |

### Pedido e pagamento (`booking-service` + `payment-service` + `psp-simulator`)

| ID | Requisito | Prio |
|---|---|---|
| RF12 | O cliente fecha o pedido a partir do hold: escolhe inteira ou meia por assento e a forma de pagamento (Pix ou cartão, ambos simulados). Preço = regras em cadeia (meia-entrada, taxa de serviço). Um pedido por hold | M |
| RF13 | Pix: a tela mostra o copia e cola e o QR, e um botão "pagar no app do banco (simulado)" | M |
| RF14 | Cartão: o simulador aprova ou recusa (taxa de recusa ajustável no modo caos) | S |
| RF15 | Pagamento aprovado → pedido confirmado, assentos vendidos e ingressos emitidos | M |
| RF16 | Pagamento recusado → pedido cancelado e assentos de volta à venda | M |
| RF17 | Pedido vencido sem pagamento → assentos de volta à venda e cobrança cancelada no banco | M |
| RF18 | Pagamento que chega depois do vencimento → estorno automático; o cliente vê "estornado" | M |
| RF19 | Webhook do banco assinado com HMAC e idempotente: duplicado ou fora de ordem não muda o resultado | M |
| RF20 | Banco fora do ar não derruba a venda: a cobrança fica pendente e é refeita | S |

### Ingressos e portaria (`booking-service`)

| ID | Requisito | Prio |
|---|---|---|
| RF21 | "Meus ingressos": evento, setor, fileira, assento, inteira/meia e QR com assinatura Ed25519 | M |
| RF22 | A portaria lê o QR pela câmera do celular. Resposta: **VÁLIDO** (setor, assento e, se for meia, "conferir documento"), **JÁ USADO** (quando e em qual portão) ou **INVÁLIDO** | M |
| RF23 | Check-in único: dois portões lendo o mesmo ingresso no mesmo instante dão um VÁLIDO e um JÁ USADO | M |
| RF31 | O pedido pago também manda os ingressos por e-mail, cada um com o seu QR, para o endereço confirmado do login. Servidor de e-mail fora do ar não segura a compra: o envio é tentado de novo | C |

### Fila virtual (`booking-service`)

| ID | Requisito | Prio |
|---|---|---|
| RF24 | Em evento com fila, o cliente entra na sala de espera e vê a posição e o tempo estimado | M |
| RF25 | A entrada acontece em lotes no ritmo do evento; quem entra recebe um passe assinado com validade | M |
| RF26 | Sem passe válido não dá para segurar assento de evento com fila | M |

### Organizador e admin

| ID | Requisito | Prio |
|---|---|---|
| RF27 | Painel de vendas do evento ao vivo: vendidos, reservados, livres e receita | S |
| RF28 | Modo caos do banco simulado: latência, taxa de erro, webhook duplicado, webhook atrasado, taxa de recusa de cartão | S |
| RF30 | Cupom de desconto do evento: o organizador cria (código, porcentagem e quantos usos), o cliente aplica no checkout e cada pedido gasta um uso, que volta se o pedido não for pago. Mais uma regra na cadeia de preço do RF12 | C |

### Login

| ID | Requisito | Prio |
|---|---|---|
| RF29 | Login pelo Keycloak (OIDC com PKCE); papéis `customer`, `organizer`, `gate` e `admin`; usuários de demonstração no realm | M |

## 2. Requisitos não funcionais

| ID | Requisito | Como se prova |
|---|---|---|
| RNF01 | **Consistência:** zero assento reservado ou vendido duas vezes | Teste de contrato com 500 threads nas duas travas + k6 + consulta de auditoria |
| RNF02 | **Desempenho:** p95 < 300 ms para segurar assento com 5 mil usuários virtuais na máquina local | Relatório do k6 no README |
| RNF03 | **Mensageria confiável:** mensagem de negócio nunca se perde (outbox) e nunca tem efeito duplo (inbox) | Testes de integração com Kafka real (Testcontainers) |
| RNF04 | **Resiliência:** circuit breaker, retry com backoff e timeout nas chamadas ao banco | Testes com o simulador em modo caos |
| RNF05 | **Escala horizontal:** booking com 2 instâncias atrás do gateway | `docker compose` sobe as duas; teste de concorrência passa nas duas |
| RNF06 | **Observabilidade:** trace de ponta a ponta (HTTP + Kafka), métricas de negócio, logs com traceId | Print do trace no Grafana |
| RNF07 | **Segurança:** JWT validado em cada serviço (não só no gateway), papel por endpoint, rate limit no gateway, webhook com HMAC, QR assinado, segredo fora do repositório | Testes de segurança nos controllers |
| RNF08 | **Arquitetura verificável:** pastas de camada e dependências checadas no build | ArchUnit (`architecture-rules`) em todo `mvn verify` |
| RNF09 | **Um banco por serviço:** nenhum serviço lê a tabela de outro | Usuários de banco separados no Postgres |
| RNF10 | **Qualidade:** testes unitários, de fatia e de integração; CI verde a cada push | GitHub Actions |
| RNF11 | **Sobe com um comando:** `docker compose up -d --build` na porta 8040 | README |
| RNF12 | **Textos da tela em pt-BR**, código em inglês | Revisão |
