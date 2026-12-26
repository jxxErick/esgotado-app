# Esgotado no celular — A ideia

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** aprovada pelo Erick em 24/12/2026
> **Próximos documentos:** [01-requirements.md](01-requirements.md) → [DESIGN.md](DESIGN.md) e [02-screens.md](02-screens.md) → [03-architecture.md](03-architecture.md) → [04-code-standards.md](04-code-standards.md) → [05-todo.md](05-todo.md)
> **Decisões:** [adr/](../adr/) (0006 em diante) · **O sistema por trás do app:** [docs/00-idea.md](../00-idea.md)

---

## 1. Em uma frase

O Esgotado no bolso, no **iPhone e no Android**, com um código só em Flutter: a pessoa entra na fila, guarda o celular e **é avisada quando chega a vez**, escolhe o assento com o dedão e mostra o ingresso na porta **mesmo sem sinal**.

## 2. Por que um app, se o site já abre no celular

| No site, pelo celular | No app |
|---|---|
| A sala de espera só funciona aberta. Com a tela apagada, a vez chega e ninguém avisa | O celular avisa na hora estimada, com o app fechado |
| O mapa rola de lado dentro da página, com assentos de 22 px | Um setor por vez, em tela cheia, com assentos do tamanho do dedo |
| Para pagar o Pix, a pessoa vai ao app do banco e volta para uma aba que o navegador pode ter recarregado | O app volta no mesmo pedido e pergunta na hora se já foi pago. O copia e cola vem primeiro, porque ninguém aponta a câmera para a própria tela |
| Na porta do show, milhares de celulares disputam o mesmo sinal, e o QR só abre com internet | O ingresso fica guardado, cifrado, e abre em modo avião com a tela no brilho máximo |
| A portaria lê pelo navegador, sem lanterna | Câmera nativa, lanterna, vibração e tela que não apaga |

## 3. Quem usa

| Quem | Papel (Keycloak) | O que faz no app |
|---|---|---|
| Cliente | `customer` | Vê os eventos, entra na fila, escolhe, paga e guarda os ingressos |
| Portaria | `gate` | Lê o QR na entrada |

O **organizador** e o **admin** ficam no site: cadastrar local, montar preço e olhar painel de vendas é trabalho de tela grande.

## 4. Como funciona

```
CLIENTE                                                                     PORTARIA
abre os eventos ──► entra na fila ──► guarda o celular                      escolhe o evento e o portão (uma vez)
                                          │                                          │
                    "Chegou a sua vez" ◄──┘ (aviso com o app fechado)       aponta a câmera, com lanterna
                          │                                                          │
      escolhe os assentos no mapa ao vivo (10 min)                          VÁLIDO, JÁ USADO ou INVÁLIDO
                          │                                                 (cor, palavra e vibração)
      copia o Pix ──► app do banco ──► volta: "Pagamento aprovado"
                          │
      ingresso guardado no aparelho ──► abre na porta, sem internet
```

O app é **mais um cliente da mesma API**. Nenhum microsserviço muda na v1: a fila, as travas dos assentos, a saga do pagamento e a conferência na portaria continuam no backend, com as provas que já existem.

## 5. Os diferenciais

| Diferencial | Como aparece |
|---|---|
| **Aviso da vez com o app fechado** | A fila do Esgotado anda em lotes de ritmo fixo, então a hora da vez é uma conta, não um palpite. O app agenda o aviso no próprio aparelho, sem servidor de push ([ADR 0009](../adr/0009-local-turn-notice.md)) |
| **Ingresso sem internet** | Carteira guardada num banco cifrado, com a chave no cofre do sistema (Keychain e Keystore) ([ADR 0008](../adr/0008-offline-tickets.md)) |
| **Mapa de 5.000 lugares na mão** | Desenhado direto na tela, ao vivo pelo SSE. Com o mapa afastado o toque aproxima; só escolhe quando o assento tem o tamanho do dedo |
| **Nada se perde quando o sistema mata o app** | O Android fecha apps em segundo plano sem avisar. A reserva, o Pix por pagar e o lugar na fila ficam numa barra que aparece em qualquer aba |
| **Uma marca, dois sistemas** | O visual de cartaz e ingresso é o mesmo do site; a navegação, os gestos e os avisos são os de cada aparelho |
| **Modo demonstração** | Uma versão do app que roda sem servidor nenhum. Quem baixa pelo GitHub mexe na fila, no mapa e no Pix de mentira, e é ela que o CI usa para testar e fotografar as telas nos dois sistemas |
| **Pastas conferidas pelo build** | A arquitetura oficial do Flutter, com um teste que quebra quando alguém põe classe no lugar errado, como o ArchUnit faz no backend ([ADR 0007](../adr/0007-official-flutter-layers.md)) |

## 6. O iPhone sem ter um Mac

O Android dá para fazer inteiro neste PC. O iPhone não: a Apple só deixa compilar num Mac. Como o repositório é público, o GitHub empresta um de graça a cada push, e a v1 usa isso.

| O quê | Android | iPhone |
|---|---|---|
| Rodar enquanto programa | Emulador, ou o celular no cabo | Não dá no Windows |
| Testar a cada push | Emulador no GitHub Actions | Simulador num Mac do GitHub Actions |
| Ver as telas | No celular | Nos prints que o CI guarda a cada push |
| Instalar num aparelho | APK, direto | Pelo TestFlight, com a conta paga da Apple (US$ 99 por ano), ou por um Mac emprestado, e aí vale 7 dias |

A v1 entrega o app do iPhone **compilado, testado e fotografado no simulador**. Pôr num iPhone de verdade fica para quando você quiser pagar a conta; nada no código muda.

## 7. Fora do escopo (por enquanto)

- **Organizador e admin:** ficam no site (§3).
- **Publicar nas lojas:** o que cada uma pediria está na [arquitetura, §16](03-architecture.md#16-se-um-dia-for-para-as-lojas).
- **Push do servidor:** o aviso da v1 é agendado no aparelho. O push fica no backlog, porque no iPhone ele exige a conta paga.
- **Portaria sem internet:** sem falar com o servidor, dois portões aceitariam o mesmo ingresso. Fica no backlog, com o que o backend precisaria ter.
- **Tema escuro:** claro de propósito, como o site e a página de login.
- **Pagamento de verdade:** o banco continua sendo o simulador.

## 8. Nomes

Na tela o app se chama **Esgotado**. No código é `soldout`, com o identificador `br.dev.erick.soldout` nos dois sistemas, na pasta `mobile/` deste repositório ([ADR 0006](../adr/0006-flutter-app-in-this-repository.md)). A versão de demonstração é **Esgotado Demo** (`br.dev.erick.soldout.demo`), para as duas caberem no mesmo celular.

## 9. O que falta você decidir

As specs já assumem a coluna do meio. Se você não mudar nada, é por ela que eu começo.

| Decisão | O que as specs assumem | A outra saída |
|---|---|---|
| Cliente e portaria no mesmo app? | Sim: a aba Portaria só aparece para quem tem o papel | Dois apps: o da portaria fica mais simples de treinar, e tudo passa a ser feito em dobro |
| iPhone de verdade | Só o simulador do CI | Pagar a conta da Apple e receber pelo TestFlight |
| Onde o código mora | Na pasta `mobile/` deste repositório | Um repositório só do app, com o contrato da API longe de quem a muda |
