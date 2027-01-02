# Esgotado no celular — Requisitos

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** aprovada
> **Base:** [00-idea.md](00-idea.md) · **Próximo:** [DESIGN.md](DESIGN.md) e [02-screens.md](02-screens.md)
>
> Prioridade: **M** = must (a v1 não sai sem), **S** = should, **C** = could (backlog).
> A coluna *Vem de* aponta o requisito do sistema ([docs/01-requirements.md](../01-requirements.md)) que o app leva para o celular. Um traço quer dizer que só existe no app.

---

## 1. Requisitos funcionais

### Eventos

| ID | Requisito | Vem de | Prio |
|---|---|---|---|
| RFM01 | Eventos à venda sem precisar de login, com busca por texto, categoria e cidade. A lista carrega mais ao chegar no fim e atualiza ao puxar | RF05 | M |
| RFM02 | Página do evento: cartaz, data, local, descrição e os setores com preço e lugares livres ao vivo. Tocar num setor abre o mapa nele | RF05, RF08 | M |
| RFM03 | Compartilhar o evento (o endereço dele no site) e abrir o local no app de mapas do celular | — | S |

### Assentos e reserva

| ID | Requisito | Vem de | Prio |
|---|---|---|---|
| RFM04 | Mapa ao vivo, um setor por vez: arrasta, aproxima com dois dedos, e só escolhe quando o assento tem o tamanho do dedo (44 pt no iPhone, 48 dp no Android). Assento escolhido que outra pessoa pegou sai da escolha com aviso | RF07, RF08 | M |
| RFM05 | Escolher por lista (fileira e número), com o mesmo efeito do mapa. É o que abre primeiro com o leitor de tela ligado | RF07 | M |
| RFM06 | Reservar até o máximo do evento, e soltar. Pedido repetido por queda de rede não cria outra reserva, e quem fecha o app a encontra ao voltar | RF09, RF10 | M |

### Fila virtual

| ID | Requisito | Vem de | Prio |
|---|---|---|---|
| RFM07 | Sala de espera: posição, quantos na frente, tempo estimado e quanto já andou. Fechar o app não perde o lugar | RF24 | M |
| RFM08 | "Avise quando for a minha vez": o celular notifica na hora estimada, com o app fechado | RF24, RF25 | M |
| RFM09 | Na vez, o app recebe o passe, mostra quanto tempo ele ainda vale e abre o mapa | RF25, RF26 | M |

### Compra

| ID | Requisito | Vem de | Prio |
|---|---|---|---|
| RFM10 | Pagamento: inteira ou meia em cada assento, cupom, Pix ou cartão, resumo, e o tempo da reserva sempre à vista | RF12, RF30 | M |
| RFM11 | Pix feito para pagar no mesmo celular: copia e cola primeiro, QR para quem paga com outro aparelho. Ao voltar do banco, o pedido se atualiza na hora | RF13 | M |
| RFM12 | Pedido com o status ao vivo até fechar: aprovado, recusado, vencido, estorno a caminho, estornado | RF14 a RF18 | M |
| RFM13 | Barra de pendência em qualquer aba: a reserva, o Pix por pagar, o passe ou o lugar na fila, com o tempo. Tocar volta para onde a pessoa parou, mesmo que o sistema tenha matado o app | RF09, RF13, RF24 | M |
| RFM14 | Meus pedidos | RF12 | M |

### Ingressos

| ID | Requisito | Vem de | Prio |
|---|---|---|---|
| RFM15 | Ingressos por evento, o próximo primeiro; os que já passaram ficam separados | RF21 | M |
| RFM16 | Ingresso já baixado abre sem internet, com o QR e a hora da última atualização | RF21 | M |
| RFM17 | Ingresso aberto: QR grande, tela no brilho máximo e sem apagar; o gesto de lado passa para o próximo do mesmo evento | RF21 | M |
| RFM18 | Lembrete no dia do evento, com o ingresso a um toque | RF21 | S |
| RFM19 | Ingresso na Carteira da Apple e na do Google | RF21 | C |

### Portaria

| ID | Requisito | Vem de | Prio |
|---|---|---|---|
| RFM20 | Escolher o evento e dar nome ao portão uma vez; o aparelho lembra | RF22 | M |
| RFM21 | Leitura contínua com a câmera nativa e a lanterna. Resposta grande, com vibração diferente para VÁLIDO e para o resto. O mesmo QR parado na frente da câmera vale uma leitura só | RF22, RF23 | M |
| RFM22 | Leitor externo, USB ou Bluetooth, digitando o código | RF22 | C |
| RFM23 | Portaria sem internet, com os check-ins sincronizados depois | RF22, RF23 | C |

### Conta e app

| ID | Requisito | Vem de | Prio |
|---|---|---|---|
| RFM24 | Entrar e criar conta pela página do Keycloak, no navegador do sistema. A pessoa continua logada quando volta outro dia | RF29 | M |
| RFM25 | Sair apaga do aparelho o login, os ingressos e os avisos agendados | RF29 | M |
| RFM26 | Ligar e desligar cada aviso: a vez na fila e o dia do evento | — | S |
| RFM27 | Modo demonstração: uma versão do app que funciona sem servidor, com eventos, fila, Pix e portaria de exemplo | — | S |
| RFM28 | Push do servidor quando a fila deixa a pessoa entrar, no lugar do aviso agendado | RF25 | C |
| RFM29 | O endereço do evento e o do e-mail dos ingressos abrem direto no app | RF31 | C |
| RFM30 | Excluir a conta pelo app. Vira **M** se o app for para as lojas, que exigem isso | — | C |

## 2. Requisitos não funcionais

| ID | Requisito | Como se prova |
|---|---|---|
| RNFM01 | **Aparelhos:** Android 7.0 (API 24) e iOS 15 para cima, o mínimo do Flutter 3.50. O celular em pé é o caso principal; deitado e em tablet também funciona, em mais de uma coluna ([telas, §11](02-screens.md#11-telas-largas)) | O CI compila os dois e roda as jornadas no emulador e no simulador; testes de tela em 360, 600 e 840 dp |
| RNFM02 | **Arquitetura verificável:** pasta, nome e dependência entre camadas conferidos no build | `architecture_test.dart` em todo `flutter test` |
| RNFM03 | **Sem internet:** os ingressos abrem em modo avião. O resto diz o que não deu para fazer e não perde o que a pessoa escolheu | Teste de cada tela sem rede, e a jornada da carteira com a rede cortada |
| RNFM04 | **Segurança:** login no Keychain e no Keystore; ingressos em banco cifrado; só HTTPS fora do desenvolvimento; nenhum segredo dentro do app; nada pessoal em log | Testes de cada regra e a lista da [arquitetura, §13](03-architecture.md#13-segurança) |
| RNFM05 | **Acessibilidade:** contraste de 4,5:1, alvos de 44 pt e 48 dp, texto do sistema até 200% sem cortar, compra e carteira inteiras com TalkBack e VoiceOver, menos movimento quando o sistema pede | Testes com as diretrizes do `flutter_test` em toda tela; TalkBack no celular a cada marco |
| RNFM06 | **Fluidez:** arrastando e aproximando um mapa de 5.000 lugares, 95% dos quadros em até 16 ms | Medido em modo *profile* num Android de verdade |
| RNFM07 | **Partida:** até 2 s do toque no ícone aos eventos na tela, com a rede local | Medido no mesmo aparelho, em modo *release* |
| RNFM08 | **Bateria e rede:** em segundo plano, nenhum stream aberto e nenhuma pergunta ao servidor | Teste do ciclo de vida em cada tela ao vivo |
| RNFM09 | **Identidade:** a mesma do site, com a navegação de cada sistema, e só o tema claro | [DESIGN.md](DESIGN.md) e testes de imagem dos componentes |
| RNFM10 | **Qualidade:** `flutter analyze` sem aviso; testes de unidade, de tela e de jornada; CI verde nos dois sistemas | GitHub Actions |
| RNFM11 | **Textos da tela em pt-BR**, código em inglês | Revisão |

As metas do RNFM06 e do RNFM07 são metas, como o p95 do k6: o número medido vai para o README, batendo ou não.
