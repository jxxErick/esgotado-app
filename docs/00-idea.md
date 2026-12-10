# Esgotado — A ideia

> **Versão:** 0.1 · **Data:** 10/12/2026 · **Status:** aprovada pelo Erick em 10/12/2026
> **Próximos documentos:** [01-requirements.md](01-requirements.md) → [02-design.md](02-design.md) → [03-todo.md](03-todo.md) · Padrões: [04-code-standards.md](04-code-standards.md) · Decisões: [adr/](adr/)

---

## 1. Em uma frase

Venda de ingressos para show disputado: **5 mil pessoas, 500 lugares, todo mundo clicando no mesmo segundo**. O Esgotado aguenta com fila virtual e um mapa de assentos que muda ao vivo na tela de todo mundo, e o README traz a prova, com teste de carga, de que **nenhum assento é vendido duas vezes**.

## 2. Por que este projeto

- **Diferente dos outros do portfólio** (cartão, finanças, provas, desconfia): nada de finanças, IA ou CRUD. O foco é sistema distribuído: concorrência, mensageria, saga, resiliência, tempo real e carga.
- **Pergunta clássica de entrevista.** "Projete um sistema de venda de ingressos" é uma das perguntas mais comuns de system design. Aqui a resposta está construída, testada e medida.
- **Estrutura limpa de verdade.** Cada microsserviço tem só pastas de camada (`controller/`, `service/`, `repository/`…), cada letra do SOLID tem uma classe para apontar, e o build quebra se alguém bagunçar as pastas.

## 3. Como funciona

```
ORGANIZADOR                       CLIENTE                                  PORTARIA
cadastra o local e os setores     entra na fila virtual (show lotado)      abre a câmera do celular
cria o evento e os preços    ──►  escolhe os assentos no mapa ao vivo ──►  lê o QR do ingresso
publica: as vendas abrem          segura por 10 min e paga (Pix simulado)  VÁLIDO ou JÁ USADO
acompanha as vendas ao vivo       recebe o ingresso com QR assinado
```

Por baixo, uma compra atravessa três microsserviços:

```
cliente → gateway → booking: entra na fila → recebe o passe → segura os assentos (10 min)
          booking ──OrderPlaced──────► payment ──► psp-simulator (gera o Pix)
          booking ◄──PaymentApproved── payment ◄── webhook "pago"
          booking: assentos VENDIDOS + ingressos com QR → o mapa atualiza pra todo mundo

a reserva venceu          → os assentos voltam para a venda
pagou depois de vencer    → estorno automático
```

## 4. Os diferenciais

| Diferencial | Como aparece |
|---|---|
| **Zero venda duplicada** | Duas travas atrás da mesma interface (UPDATE condicional no Postgres e script Lua no Redis); teste com 500 threads brigando pelo mesmo assento; k6 comparando as duas |
| **Escala horizontal de verdade** | O booking roda com 2 instâncias de propósito: a trava não pode depender da memória de uma JVM |
| **Saga com compensação** | Pedido vencido libera os assentos; pagamento atrasado vira estorno; outbox/inbox garantem que nenhuma mensagem se perde nem é processada duas vezes |
| **Fila virtual** | Sala de espera com posição ao vivo, entrada em lotes e passe assinado |
| **Mapa ao vivo** | Assento muda de cor na tela de todo mundo (SSE) quando alguém reserva ou compra |
| **Modo caos** | O banco simulado fica lento, cai, manda webhook duplicado ou fora de ordem; circuit breaker, retry e timeout seguram |
| **Portaria** | O celular lê o QR pela câmera; dois portões lendo o mesmo ingresso no mesmo instante dão um VÁLIDO e um JÁ USADO |
| **Observabilidade** | Um clique em "comprar" aparece como um trace só no Grafana, do gateway ao simulador |

## 5. Quem usa

| Quem | Papel (Keycloak) | O que faz |
|---|---|---|
| Cliente | `customer` | Vê a vitrine, entra na fila, reserva, paga, guarda os ingressos |
| Organizador | `organizer` | Cadastra locais e eventos, define preços, publica, acompanha as vendas |
| Portaria | `gate` | Lê o QR na entrada |
| Admin | `admin` | Liga o modo caos do banco simulado |

## 6. Fora do escopo (por enquanto)

- Pagamento real: o banco é um simulador. Trocar por um PSP de verdade é escrever um `PspClient` novo.
- Pista sem assento marcado: na v1 todo setor tem fileira e número.
- Revenda e transferência de ingresso, cupom, e-mail.
- Deploy em nuvem ou Kubernetes: a v1 sobe com `docker compose`.

## 7. Nome

**Esgotado** é o nome que aparece na tela (pt-BR). No código o nome é `soldout` (pacote `br.dev.erick.soldout`), o repositório é `esgotado-app` e a porta é a **8040**, seguindo a escadinha 8080 (cartão) → 8070 (finanças) → 8060 (provas) → 8050 (desconfia).
