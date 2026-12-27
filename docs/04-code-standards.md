# Esgotado — Padrões de código

> **Versão:** 0.1 · **Data:** 10/12/2026
> **Base:** [02-design.md](02-design.md) · **Decisão das pastas:** [ADR 0002](adr/0002-layers-at-service-root.md)

---

## 1. Estrutura de pastas

### 1.1 O repositório

```
esgotado-app/
├── gateway/                 Spring Cloud Gateway (a única porta da API)
├── services/
│   ├── catalog-service/     eventos, locais, setores, assentos, preços
│   ├── booking-service/     fila virtual, holds, pedidos, ingressos, check-in
│   └── payment-service/     cobranças, webhooks, estornos
├── psp-simulator/           o banco falso, com modo caos
├── architecture-rules/      as regras do §2 em ArchUnit (só em teste), iguais para todos
├── message-contracts/       o JSON Schema de cada mensagem entre serviços (só em teste)
├── frontend/                Angular
├── infra/                   init do Postgres, realm e tema de login do Keycloak, Grafana
├── load-tests/              k6
├── docs/                    specs e adr/
├── docker-compose.yml
└── pom.xml                  pai: só versões e plugins, nenhum código compartilhado
```

Cada app tem o próprio `pom.xml`, `Dockerfile`, banco e testes. **Nenhum código de produção é compartilhado entre serviços**: em comum só existem a régua de arquitetura e os contratos das mensagens, e só nos testes.

### 1.2 Dentro de um serviço

O microsserviço já é a fronteira do negócio, então **não existe pasta de módulo dentro dele**. Na raiz do pacote ficam só as pastas de camada, e cada uma guarda **todas** as classes daquele tipo:

```
booking-service/src/main/java/br/dev/erick/soldout/booking/
├── BookingServiceApplication.java
├── controller/      todos os controllers
├── listener/        todos os listeners do Kafka
├── service/         todos os services
│   ├── lock/        (subpasta só para uma família de estratégias)
│   └── pricing/
├── repository/      todos os repositories
├── client/          todos os clients
├── model/           todas as entidades e enums
├── dto/             todos os requests, responses e mensagens
├── config/          todas as configurações
└── exception/       todas as exceções e o handler
```

| Pasta | O que entra | Nome |
|---|---|---|
| `controller/` | Entrada HTTP (REST e SSE): valida o request, chama um service, devolve DTO | `*Controller` |
| `listener/` | Entrada do Kafka: lê a mensagem, chama um service. É o "controller" das mensagens | `*Listener` |
| `service/` | Regra de negócio, orquestração e as interfaces das estratégias | `@Service` termina em `Service`; estratégia diz o que é (`PostgresSeatLockStrategy`) |
| `repository/` | Acesso a dados: Spring Data JPA, SQL nativo, Redis | `*Repository` |
| `client/` | Saída para outro sistema: HTTP (banco), Kafka, e-mail | `*Client` |
| `model/` | Entidades JPA, enums e value objects | Substantivo do negócio (`Hold`, `SeatStatus`) |
| `dto/` | Requests, responses e mensagens do Kafka. Sempre `record` | `*Request`, `*Response`, `*Message` |
| `config/` | `@Configuration` e `@ConfigurationProperties` | `*Config`, `*Properties` |
| `exception/` | Exceções de negócio e o `ApiExceptionHandler` | `*Exception`, `*Handler` |

**Subpasta** só dentro de `service/`, um nível, para juntar uma família de estratégias que se trocam entre si (`service/lock/`, `service/pricing/`, `service/method/`). Nas outras camadas a pasta é plana.

**Não existem** `common/`, `shared/`, `util/`, `helper/`, `spi/`, `impl/` nem pasta por assunto no lugar de uma camada.

## 2. Regras que o build confere

As regras moram em `architecture-rules/` (ArchUnit) e todo serviço tem um `ArchitectureTest` que roda todas. Quebrou uma, o `mvn verify` e o CI ficam vermelhos.

| # | Regra |
|---|---|
| R1 | Toda classe fica numa das pastas da tabela do §1.2, direto na raiz do serviço. Na raiz, só a classe `*Application` |
| R2 | Subpasta só dentro de `service/`, e de um nível só |
| R3 | `controller` e `listener` não são usados por ninguém; `service` só é usado por `controller`, `listener`, `service` e `config`; `repository` e `client` só por `service` e `config` |
| R4 | `model` não depende de nenhuma outra camada além de `exception` |
| R5 | Sufixos da tabela do §1.2 em cada pasta |
| R6 | Anotação no lugar certo: `@RestController` só em `controller`, `@KafkaListener` só em `listener`, `@Entity` só em `model`, `@Configuration` e `@ConfigurationProperties` só em `config`, `@RestControllerAdvice` só em `exception` |
| R7 | `dto` só tem `record` |
| R8 | `service` não conhece infraestrutura: nada de Kafka, Redis, JDBC, HTTP, SMTP, servlet ou `ResponseEntity`. Isso fica em `repository/` e `client/`, atrás de uma interface |
| R9 | Controller nunca recebe nem devolve entidade |
| R10 | Injeção só por construtor; sem `System.out`, `printStackTrace` ou `java.util.logging`; sem lançar `RuntimeException`/`Exception` genérica |

```
controller ─┐
            ├──► service ──► repository
listener ───┘        └─────► client
                (todos podem usar model, dto, exception e config)
```

## 3. SOLID no Esgotado

Cada letra tem uma classe para apontar na entrevista.

### S — Responsabilidade única

| Classe | O único motivo para mudar |
|---|---|
| `HoldController` | O formato HTTP da reserva |
| `HoldService` | A regra da reserva (máximo por pedido, um hold ativo, tudo ou nada) |
| `EventSeatRepository` | O SQL dos assentos |
| `HoldExpirationService` | A política de vencimento |
| `OutboxRelayService` | A entrega das mensagens ao Kafka |

### O — Aberto para extensão, fechado para modificação

O preço é uma cadeia de regras. Regra nova é classe nova; o `PricingService` não muda:

```java
public interface PriceRule {
    PriceBreakdown apply(PricingContext context, PriceBreakdown current);
}

@Component
@Order(10)
public class HalfPriceRule implements PriceRule { ... }   // meia-entrada: metade do preço do setor

@Component
@Order(20)
public class ServiceFeeRule implements PriceRule { ... }  // taxa de serviço sobre o valor do ingresso
```

A forma de pagamento segue o mesmo desenho: `PaymentMethodHandler` com `PixPaymentHandler` e `CardPaymentHandler`.

### L — Substituição de Liskov

`PostgresSeatLockStrategy` e `RedisSeatLockStrategy` herdam o **mesmo** teste de contrato. Qualquer uma pode entrar no lugar da outra sem o `HoldService` perceber:

```java
abstract class SeatLockStrategyContract {
    protected abstract SeatLockStrategy strategy();

    @Test
    void onlyOneOfFiveHundredConcurrentHoldsWinsTheSameSeat() { ... }

    @Test
    void overlappingHoldsNeverBothWin() { ... }
}

class PostgresSeatLockStrategyTest extends SeatLockStrategyContract { ... }
class RedisSeatLockStrategyTest extends SeatLockStrategyContract { ... }
```

### I — Segregação de interfaces

Quem emite o ingresso só assina; a portaria só confere. Uma classe implementa as duas, mas cada lado depende só do que usa:

```java
public interface TicketSigner { String sign(TicketClaims claims); }
public interface TicketVerifier { Optional<TicketClaims> verify(String code); }

@Component
public class Ed25519TicketCodec implements TicketSigner, TicketVerifier { ... }
```

### D — Inversão de dependência

O service depende de abstração, nunca de Kafka ou HTTP:

| Service | Depende de | Implementação |
|---|---|---|
| `OrderService` | `MessagePublisher` | `OutboxMessagePublisher` (grava na outbox) |
| `OutboxRelayService` | `MessageBrokerClient` | `KafkaMessageBrokerClient` |
| `PaymentService` | `PspClient` | `HttpPspClient` (`RestClient` + circuit breaker) |

Trocar o banco falso por um PSP de verdade é escrever um `PspClient` novo.

## 4. Clean code no dia a dia

1. **Nomes que contam a intenção:** `hold.isExpiredAt(now)`, não `check()`; nada de `data`, `info`, `manager`, `util`.
2. **Funções pequenas** (alvo ~20 linhas), um nível de abstração por função, guard clauses no lugar de `if` aninhado.
3. **Sem parâmetro booleano de controle:** `release(hold, ReleaseReason.EXPIRED)`, não `release(hold, true)`.
4. **Imutável por padrão:** `record`, `List.copyOf`, campos `final`. Entidade muda só por método com nome de negócio (`order.confirm(now)`), nunca por setter solto.
5. **Sem número mágico:** limites em `@ConfigurationProperties` (`soldout.booking.hold-duration`).
6. **`null`:** `Optional` só em retorno; coleção vazia em vez de `null`.
7. **Exceções de negócio** (`SeatUnavailableException`) viram Problem Details em pt-BR no `ApiExceptionHandler`; nunca `catch (Exception e) {}`.
8. **Comentário** curto, em inglês, só o *porquê*. Se precisa explicar o *quê*, renomeie ou extraia.
9. **Log sem dado pessoal:** ids sim; nome, e-mail, copia e cola do Pix, não.
10. **Classes coesas** (alerta acima de ~200 linhas); sem código morto, sem `TODO` órfão.

## 5. Java e Spring

- Código em **Java 21** (o JDK local é o 23), rodando no **JRE 25** da imagem Docker.
- `record` para DTO, mensagem, value object e configuração; `sealed` + `switch` sem `default` para hierarquias fechadas; `var` só quando o tipo é óbvio; nada em *preview*.
- Threads virtuais ligadas (`spring.threads.virtual.enabled=true`).
- Job novo (`@Scheduled`) ganha a sua thread em `spring.task.scheduling.pool.size`: sem isso, um job lento segura os outros ([design §6](02-design.md#6-outbox-e-inbox)).
- Injeção só por construtor; controller magro (`@Valid` no `record`, um service, devolve DTO).
- Número de request é `Integer` com `@NotNull`, não `int`: o Jackson 3 recusa primitivo ausente antes da validação, e o cliente receberia "corpo ilegível" em vez do campo que faltou.
- Constraint direto num parâmetro do controller (`@RequestHeader @NotBlank`) liga a validação de método, e aí o erro do corpo chega como `HandlerMethodValidationException`, não `MethodArgumentNotValidException`. O `ApiExceptionHandler` trata os dois e devolve `fields` do mesmo jeito.
- `@Transactional` no service (`readOnly = true` nas leituras). **Nunca segurar transação esperando rede**: chamada ao banco simulado acontece fora da transação. A única exceção é o relay da outbox, que espera o Kafka confirmar (no máximo segundos) dentro da transação de propósito: é o `pg_try_advisory_xact_lock` dela que garante um relay só e, com isso, a ordem.
- Configuração em `@ConfigurationProperties` com `record` + `@Validated`.
- HTTP de saída: interface `@HttpExchange` sobre `RestClient`, timeout explícito, circuit breaker no `client/`.
- Erros: `ProblemDetail` com `title` e `detail` em pt-BR e `type` estável.
- Flyway: uma migration por mudança; nunca editar migration aplicada.
- `Clock` injetado; nada de `Instant.now()` solto.

## 6. Mensagens

- Tópico por agregado: `<agregado>.events` (`order.events`); chave = id do agregado.
- Nome no passado (`OrderPlaced`, `PaymentApproved`); o `record` termina em `Message` (`OrderPlacedMessage`) e mora em `dto/` de cada serviço, sem biblioteca compartilhada.
- Mensagem de negócio sai **só** pela outbox (`MessagePublisher`); consumidor passa **sempre** pelo inbox (`processed_message`).
- Listener só traduz: lê os cabeçalhos, chama um service. Regra fica no service.
- Serviço nunca lê o banco de outro serviço: precisa do dado, recebe por mensagem e guarda uma cópia.

## 7. Angular 22

- Standalone, zoneless e OnPush; estado com signals; `input()`, `output()` e `inject()`.
- `src/app/core/` (auth, interceptors, layout, e o que mais de uma tela usa: components, models, pipes, services) e `src/app/features/<tela>/` com `pages/`, `components/`, `services/` e `models/`. Mesma ideia do backend: lista fechada, pasta por tipo.
- Páginas falam com a API; componentes só recebem `input` e emitem `output`.
- TypeScript `strict` e `strictTemplates`, sem `any`; textos em pt-BR; tudo operável por teclado e legível em 360 px.
- Testes com Vitest (`ng test`): HTTP pelo `HttpTestingController`, e o Keycloak e o stream ao vivo falsos de `src/testing/`, que fica fora do build do site.

## 8. Testes

- **Pirâmide:** muitos unitários (services com Mockito, regras de preço, máquinas de estado), alguns de fatia (`@WebMvcTest` com JWT falso, `@DataJpaTest`), alguns de integração (`@SpringBootTest` + Testcontainers com Postgres, Kafka, Redis e Mailpit de verdade).
- **Especiais deste projeto:** contrato das travas (500 threads), dois portões no check-in, saga com mensagens reais, ArchUnit.
- Nome conta o comportamento: `rejectsHoldWhenAnySeatIsTaken()`. Arrange / Act / Assert, AssertJ, um comportamento por teste.
- Mock só em borda; banco de verdade, nunca H2.
- Cobertura (JaCoCo) é piso, não meta.
- **Contrato das mensagens:** o `PublishedMessagesContractTest` de cada serviço leva cada mensagem do service até a outbox e confere o JSON contra o contrato; os testes dos listeners recebem o exemplo do contrato e conferem que nenhum campo se perdeu. Mensagem nova começa pelo arquivo em `message-contracts/` ([ADR 0005](adr/0005-message-contracts.md)).
- **Mutação (PIT):** as regras de preço e as máquinas de estado (pedido, reserva, cupom, e-mail dos ingressos, pagamento e estorno) passam pelo PIT com os mutadores `STRONGER`, contra os próprios testes unitários, e todo mutante tem que morrer (`mutationThreshold` 100). Mutante vivo é teste faltando ou código que não muda nada; os dois casos já apareceram, e o código que não mudava nada saiu. Os getters de id gerado pelo JPA ficam de fora. Classe nova dessas famílias entra na lista `targetClasses` do `pom.xml` do serviço, e o teste dela em `targetTests`.

## 9. Git

- Conventional commits com descrição curta em inglês: `feat: add seat lock strategies`.
- Branch `develop` (padrão do repositório); um commit por passo relevante e push a cada marco.
- Repositório público: nada confidencial versionado (`.env` fica fora). Sem trailer de coautoria do Claude.

## 10. Definition of Done

- [ ] `mvn verify` verde, inclusive o `ArchitectureTest`
- [ ] Classe nova na pasta certa, com o sufixo certo
- [ ] Mensagem nova documentada no [02-design §4](02-design.md#4-mensagens)
- [ ] Migration Flyway quando mexer no banco
- [ ] Textos de tela em pt-BR; nenhum dado pessoal em log
- [ ] Tarefa marcada no [03-todo](03-todo.md)

## 11. Ferramentas no build

| Ferramenta | Para quê | Quando roda |
|---|---|---|
| ArchUnit 1.5 (`architecture-rules`) | Pastas, camadas, sufixos e dependências | `mvn verify` |
| Spotless (palantir-java-format) | Formatação | `mvn verify` (`mvn spotless:apply` corrige) |
| JaCoCo | Cobertura mínima | `mvn verify` |
| Testcontainers 2 | Postgres, Kafka, Redis e Mailpit de verdade nos testes | `mvn verify` |
| GreenMail 2 | Um servidor SMTP dentro do teste: o que o cliente de e-mail manda, e o que ele faz quando o servidor recusa ou não responde | `mvn verify` |
| json-schema-validator 3 (`message-contracts`) | As mensagens entre os serviços seguem o contrato | `mvn verify` |
| PIT 1.31 (mutadores `STRONGER`) | Testes que percebem cada mudança nas regras de preço e nas máquinas de estado | Sob demanda e no CI (`mutation.yml`), quando essas classes mudam |
| k6 | Carga e prova de consistência | Sob demanda (Marco 9) |
| Dependabot | Dependências | Semanal |
