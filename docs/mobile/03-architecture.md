# Esgotado no celular — Arquitetura

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** proposta
> **Base:** [01-requirements.md](01-requirements.md), [02-screens.md](02-screens.md) e o [design do sistema](../02-design.md) · **Próximo:** [04-code-standards.md](04-code-standards.md)
> **Decisões:** [ADR 0006](../adr/0006-flutter-app-in-this-repository.md) (Flutter, neste repositório) · [ADR 0007](../adr/0007-official-flutter-layers.md) (camadas) · [ADR 0008](../adr/0008-offline-tickets.md) (ingresso sem internet) · [ADR 0009](../adr/0009-local-turn-notice.md) (aviso da vez)

---

## 1. Visão geral

```
┌──────────────────────────── app (mobile/) ────────────────────────────┐
│  ui/        View  ──toque──►  ViewModel        estado imutável        │
│               ▲                  │                                    │
│               └──────estado──────┤                                    │
│  domain/                      UseCase          só quando junta        │
│                                  │             repositórios           │
│  data/                       Repository        a fonte da verdade     │
│                                  │                                    │
│                               Service          HTTP, SSE, cofre,      │
│                                  │             banco, câmera, avisos  │
└──────────────────────────────────┼────────────────────────────────────┘
                                   ▼
                   nginx :8040 ──► /api (gateway)  e  /auth (Keycloak)
```

O app é mais um cliente da mesma API. Ele **não calcula preço, não decide de quem é o assento e não valida ingresso**: pergunta ao servidor e mostra. O que é dele é o que o site não alcança: o aviso com o app fechado, a carteira sem internet, o cofre do sistema e a câmera.

O dado anda num sentido só. O toque desce até o serviço, a resposta sobe até a tela, e nenhuma tela muda o estado de outra.

## 2. Versões e pacotes

Conferidas em 24/12/2026 no site do Flutter e no pub.dev.

| O quê | Versão | Observação |
|---|---|---|
| Flutter, Dart | 3.50.4, 3.14.4 | Fixada com o `fvm` em `.fvmrc`, a mesma no PC e no CI |
| Android | 7.0 (API 24) até a 17 (API 37) | O mínimo do Flutter 3.50 |
| iOS | 15 até 27 | Idem |

| Para quê | Pacote | Por que este |
|---|---|---|
| Peças de tela | `material_ui` 1.14, `cupertino_ui` 1.1 | O Material e o Cupertino saíram de dentro do Flutter; os antigos estão obsoletos desde a 3.50 |
| Rotas | `go_router` 18.2 | Do time do Flutter. Abas com história própria, link e volta |
| Dependências | `provider` 6.1 | O que a arquitetura oficial usa |
| HTTP | `http` 1.7 | Cliente que se embrulha em outro (§6), e já vem com repetição |
| Login | `flutter_appauth` 13.3 | Usa o navegador do sistema, com PKCE |
| Cofre | `flutter_secure_storage` 11.2 | Keychain e Keystore |
| Banco | `drift` 2.36 com `sqlite3` 3.9 | SQL com tipos, migração testável e o SQLite cifrado (§11) |
| Modelos | `freezed` 4.0, `json_serializable` 6.15 | Imutáveis, com cópia e comparação geradas |
| Câmera | `mobile_scanner` 7.5 | ML Kit no Android e Vision no iPhone, com lanterna |
| QR na tela | `qr` 4.0 | Só o cálculo; quem desenha é o app. O `qr_flutter` está parado desde 2023 |
| Avisos | `flutter_local_notifications` 23.2, `timezone` 0.11 | Agenda no aparelho, com hora exata |
| Tela | `screen_brightness` 2.1, `wakelock_plus` 1.8 | Brilho e tela acesa no ingresso e na portaria |
| Sair do app | `url_launcher` 6.3, `share_plus` 13.3 | Banco simulado, mapas e compartilhar |
| Datas e dinheiro | `intl` 0.20 | pt-BR |
| Testes | `mocktail`, `fake_async`, `alchemist`, `patrol` | [Padrões, §6](04-code-standards.md#6-testes) |

Não entra pacote de "está conectado?" (`connectivity_plus`): ter Wi-Fi não quer dizer que o servidor responde. O app descobre que está sem internet quando um pedido falha.

## 3. Camadas

A árvore completa, com o nome de cada tipo de classe, está nos [padrões, §1](04-code-standards.md#1-pastas). Aqui vai quem pode falar com quem:

| Camada | Faz | Pode usar | Nunca usa |
|---|---|---|---|
| `ui/features/*/views` | Desenha o estado e passa o toque adiante | O ViewModel dela, `ui/core` | Repositório, serviço, `http` |
| `ui/features/*/view_models` | Guarda o estado da tela e chama os dados | Interfaces de repositório, use cases, `domain/models` | Widget, `BuildContext`, serviço |
| `domain/use_cases` | Regra que junta repositórios | Interfaces de repositório, `domain/models` | `ui`, serviço |
| `domain/models` | O que as coisas são (`Hold`, `Seat`, `Ticket`) | Só Dart | Flutter, JSON, banco |
| `data/repositories` | A fonte da verdade: busca, guarda, converte | Serviços, `data/models`, `domain/models` | `ui`, outro repositório |
| `data/services` | Um serviço por porta de saída, sem estado | Pacotes, `data/models` | Repositório |

**Os repositórios**, um por assunto do servidor: `EventRepository`, `SeatRepository`, `HoldRepository`, `WaitingRoomRepository`, `OrderRepository`, `TicketRepository`, `CheckInRepository`. E os do aparelho: `SessionRepository` (login), `PendingRepository` (§10), `NoticeRepository` (avisos agendados, §9), `SettingsRepository`.

**Os use cases** são cinco, porque só cinco regras juntam repositórios:

| Use case | Junta |
|---|---|
| `HoldSeatsUseCase` | Passe da fila, reserva e pendência |
| `PlaceOrderUseCase` | Pedido e pendência |
| `WatchPendingUseCase` | Reserva, pedido e fila, na ordem da barra |
| `ScheduleTurnNoticeUseCase` | Fila, ajustes e avisos |
| `SignOutUseCase` | Login, ingressos, pendências e avisos: apaga tudo |

## 4. O estado da tela

Cada ViewModel tem **um** estado imutável e um `Command` por ação. O `Command` e o `Result` são os da documentação do Flutter: ele sabe se está rodando, guarda o resultado e **ignora o segundo toque** enquanto o primeiro não voltou.

```dart
class CheckoutViewModel extends ChangeNotifier {
  CheckoutViewModel({required HoldRepository holds, required PlaceOrderUseCase placeOrder})
    : _holds = holds,
      _placeOrder = placeOrder {
    load = Command1(_load);
    submit = Command0(_submit);
  }

  final HoldRepository _holds;
  final PlaceOrderUseCase _placeOrder;

  late final Command1<void, String> load;
  late final Command0<Order> submit;

  CheckoutState get state => _state;
  CheckoutState _state = const CheckoutState();

  void chooseType(String seatId, TicketType type) {
    _state = _state.withType(seatId, type);
    notifyListeners();
  }

  Future<Result<Order>> _submit() => _placeOrder(_state.toDraft());
}
```

O ViewModel nasce na rota, dentro de um `ChangeNotifierProvider`, e morre com ela. A View escuta com `ListenableBuilder`, e escuta só o pedaço que muda onde o quadro conta: o relógio e o mapa têm o próprio `Listenable`. O que aparece uma vez só, como "C7 acabou de ser reservado", é um campo do estado que a View mostra e devolve com `noticeShown()`.

**Erro é valor, não exceção.** O repositório devolve `Result<T>`: `Ok` ou `Failed`. Os tipos de falha são quatro, e cada um pede uma coisa diferente da tela:

| Falha | Quando | O que a tela faz |
|---|---|---|
| `OfflineFailure` | Uma leitura não chegou ao servidor | Diz "sem internet" e mostra o que tem guardado |
| `NoAnswerFailure` | Uma **escrita** ficou sem resposta. Pode ter acontecido ou não | Pergunta ao servidor antes de tentar de novo (§10, §12) |
| `ServerFailure` | O servidor respondeu com Problem Details | Mostra o `title` e o `detail`, que já vêm em pt-BR; o `type` decide o próximo passo |
| `SessionEndedFailure` | O login acabou de vez | Pede para entrar e volta para o mesmo lugar |

A segunda linha é a que mais importa aqui: dizer "deu erro" para quem acabou de comprar é pior que esperar.

## 5. Rotas

`go_router` com `StatefulShellRoute`: cada aba tem a própria pilha, e as telas da compra ficam por cima das abas.

| Rota | Tela | Quem |
|---|---|---|
| `/eventos` | T1 | Todos |
| `/eventos/:id` | T3 | Todos |
| `/eventos/:id/assentos?setor=` | T4 e T5 | Todos olham; reservar pede login |
| `/eventos/:id/fila` | T6 | Logado |
| `/checkout/:holdId` | T7 | Logado |
| `/pedidos`, `/pedidos/:id` | T12, T8 | Logado |
| `/ingressos`, `/ingressos/:eventId` | T9, T10 | Logado; sem internet, abre do banco |
| `/conta` | T11 | Todos |
| `/portaria`, `/portaria/leitura` | T13, T14 | `gate` |

- **Login não é uma rota.** A ação que precisa dele chama `SessionRepository.signIn()`, o navegador abre por cima e, na volta, a ação continua. A pessoa nunca sai da tela em que estava.
- **Só `/portaria` tem guarda de rota**, pelo papel no token. As outras mostram "Entre para ver" no próprio lugar. A guarda é conforto: quem manda é o servidor, que confere o papel de novo.
- **Os parâmetros são conferidos.** `:id` que não é UUID vai para Eventos. O link pode ter vindo de qualquer lugar.
- **Depois do pedido, `go` e não `push`:** a pilha vira Eventos e Pedido, e voltar não cai num pagamento que já fechou.

## 6. Rede

Um `http.Client` embrulha o outro, e cada um faz uma coisa. Trocar o de dentro pelo da demonstração não muda nenhum dos de fora.

```
ApiHttpClient            JSON, prazos, Problem Details → falhas do §4
 └─ AuthenticatedClient  põe o token; no 401, renova uma vez e repete
     └─ RetryClient      repete só o que pode ser repetido
         └─ ServerClockClient   acerta o relógio pelo cabeçalho Date
             └─ IOClient        a rede de verdade (ou o DemoClient)
```

**O que se repete sozinho**, até 2 vezes, em queda de rede, 429 ou 503. Espera o que o `Retry-After` manda mais um sorteio de até 1 s, para os celulares não voltarem todos no mesmo instante:

| Pedido | Repete? | Por quê |
|---|---|---|
| Todo `GET` | Sim | Não muda nada |
| `POST /holds` | Sim | Vai com a mesma `Idempotency-Key`: o servidor devolve a mesma reserva |
| `POST /orders` | Sim | Uma reserva só vira um pedido; repetir devolve o mesmo |
| `POST /waiting-room/{id}/join` | Sim | Entrar de novo guarda o mesmo lugar, ou devolve o mesmo passe |
| `DELETE /holds/{id}` | Sim | Se a primeira já soltou, vem um 409; o app lê a reserva e vê que ela acabou |
| `POST /check-ins` | **Nunca** | A segunda leitura diz JÁ USADO (§12) |

**Prazos:** 5 s para conectar e 35 s pela resposta. Parece muito, e é de propósito: na abertura das vendas o booking deixa um pedido esperando na porta por até 30 s antes de recusar ([design, §14](../02-design.md#14-prova-de-carga)). Desistir antes só mandaria o mesmo pedido de volta para o fim da fila. Passados 5 s, a tela avisa que está demorando. O stream do mapa não tem prazo total: o servidor manda sinal a cada 15 s, e 40 s de silêncio contam como queda.

**O relógio é o do servidor.** O celular pode estar minutos adiantado, e aqui minuto é dinheiro. O app compara o cabeçalho `Date` de cada resposta com a hora local e guarda a diferença. Todo prazo (reserva, passe, Pix) é contado na hora do servidor, e o aviso é agendado como "daqui a tanto tempo".

**Modelos da API** (`*ApiModel`) espelham o JSON. O repositório converte para o modelo do app. Campo novo no JSON é ignorado; valor novo num enum vira `unknown`, e a tela mostra o texto neutro em vez de quebrar.

## 7. Login

O Keycloak e as contas são os do site. O app nunca vê a senha.

1. `flutter_appauth` abre a página do Keycloak no navegador do sistema, com PKCE. No iPhone, numa janela que não guarda sessão. "Criar conta" abre o endereço de cadastro do mesmo realm.
2. O Keycloak devolve para `br.dev.erick.soldout:/login`, e o pacote troca o código pelos tokens.
3. O token de acesso, de 15 minutos, fica **só na memória**. O de renovação (`offline_access`) vai para o cofre do sistema. Com 30 dias sem abrir o app, o Keycloak encerra, e a pessoa entra de novo.

| Regra | Por quê |
|---|---|
| Renova quando faltam 60 s, ou no 401 | O pedido não perde a viagem |
| Uma renovação por vez; quem chega espera a mesma | Cinco pedidos ao abrir o app não viram cinco renovações |
| Falha de rede na renovação **não** desloga | Sem sinal na porta do show, o login continua valendo |
| Só `invalid_grant` encerra a sessão | É a resposta de quem foi deslogado de verdade |
| `prompt=login` | Quem já entrou no site pelo mesmo navegador cairia direto naquela conta, sem escolher. Assim o Keycloak sempre pergunta |
| Sair revoga o token no servidor e apaga o aparelho | Se a rede falhar, apaga o aparelho do mesmo jeito |
| Banco novo com credencial velha no cofre: apaga a credencial | O Keychain do iPhone sobrevive à desinstalação |

Os papéis vêm do token (`realm_access.roles`) e só decidem o que aparece.

## 8. O mapa ao vivo

O mapa são duas respostas: a foto (`GET …/seats`) e o stream do que muda (`GET …/seats/stream`, SSE). `SeatRepository.watch(eventId)` entrega as duas como uma coisa só, na mesma ordem que o site já usa:

1. Abre o stream e guarda o que chegar.
2. Busca a foto e aplica o que chegou por cima. Nenhuma mudança cai no vão entre as duas.
3. Caiu, ou ficou 40 s calado: a tela diz "Reconectando…" e o app tenta em 1, 2, 4, 8 segundos, até 30, com um sorteio em cima. Quando volta, busca a foto de novo, porque o que mudou no meio não chega depois.
4. App em segundo plano: fecha o stream. De volta: recomeça do passo 1.

O servidor encerra toda conexão aos 30 minutos. Para o app é só mais uma reconexão.

**O SSE é lido sem pacote.** O `SeatStreamService` lê a resposta linha a linha e junta os campos `event` e `data` até a linha vazia. São poucas linhas, com teste para o que costuma quebrar: pedaço cortado no meio de um acento, comentário de sinal de vida e duas mensagens no mesmo pacote.

**A foto é grande.** Um evento de 5.000 lugares tem uns 440 KB de JSON (136 KB comprimidos na rede). Ela vira objeto fora da thread da tela (`Isolate.run`), para não travar a rolagem.

**O desenho é uma tela só, não 5.000 widgets:**

| Decisão | Por quê |
|---|---|
| Um `CustomPainter` por setor, dentro de um `InteractiveViewer` | Arrastar, aproximar, inércia e limites já vêm prontos do Flutter |
| O setor é uma grade: o assento debaixo do dedo sai de uma divisão | Não precisa procurar entre milhares a cada toque |
| Só as fileiras e colunas que aparecem são desenhadas | Com o mapa no tamanho do dedo são uns 60 assentos |
| Números prontos num cache, e só quando cabem | Texto é o que mais custa desenhar |
| Letras das fileiras e miniatura em camadas próprias | Uma mudança de assento não redesenha o resto |

A primeira versão desenha um quadrado por assento. Se a medida do RNFM06 não passar, entra o `drawRawAtlas`, que desenha todos numa chamada só a partir de uma imagem com os cinco estados. Medir vem antes de complicar.

**A escolha convive com o que muda.** O ViewModel guarda os assentos escolhidos; a cada mudança, o que deixou de estar livre sai da escolha e vira aviso.

## 9. A fila e o aviso da vez

A decisão está no [ADR 0009](../adr/0009-local-turn-notice.md): o aviso é agendado no aparelho, porque a hora da vez é uma conta.

```
POST join ──► GET /waiting-room/{id} ──► WAITING: posição, espera, quando perguntar de novo
                    ▲                        │
                    └── com o app aberto ────┤
                                             └──► NoticeRepository: agora + espera + 3 s
      (app fechado, nenhuma pergunta) ············ o sistema mostra o aviso
toque no aviso ──► pergunta ao servidor ──► ADMITTED: abre o mapa
                                            WAITING:  volta para a fila e agenda a hora nova
                                            404:      o passe venceu; oferece entrar de novo
```

- **Com o app aberto**, pergunta quando o servidor mandou (`retryAfterSeconds`, no máximo 30 s), nem antes nem depois. Esse número já existe para 5.000 telas não perguntarem juntas.
- **Em segundo plano não pergunta nada.** Ao voltar, pergunta na hora.
- **Um aviso por evento.** O novo substitui o antigo; entrar na vez com o app aberto cancela.
- **Reiniciar o celular não perde o aviso:** o pacote agenda de novo na partida do Android; no iPhone quem guarda é o sistema.
- **O passe fica só na memória.** Se o app for fechado, a mesma pergunta traz o mesmo passe de volta enquanto ele valer. No banco fica só a hora em que vence.

| Permissão | Quando | Sem ela |
|---|---|---|
| Notificações (iPhone; Android 13 em diante) | No toque em "Avise quando for a minha vez" | Não há aviso. A tela diz a que horas voltar |
| Alarmes e lembretes (vem desligada no Android 14 em diante) | Logo depois, com a explicação | O aviso é agendado sem hora exata e pode atrasar 1 hora ou mais. A tela diz isso |

O app confere as duas toda vez que a tela da fila abre, porque a pessoa pode desligar nos ajustes.

## 10. A compra e o que ficou pendente

A regra que atravessa tudo: **sem resposta não é erro.** Se a rede cair depois do toque, o servidor pode ter feito a parte dele.

| Passo | O que protege |
|---|---|
| Reservar | A `Idempotency-Key` nasce no toque e vale até chegar uma resposta. Repetir com ela devolve a mesma reserva |
| O app foi fechado no meio da reserva | O servidor responde `active-hold` com o `holdId` na próxima tentativa, e a tela oferece continuar |
| Fechar pedido | Uma reserva vira um pedido só. Sem resposta, inteira, meia e cupom ficam travados na tela até o servidor responder, porque ele pode já ter fechado com aquelas escolhas |
| Ver se pagou | Pergunta a cada 2 s com a tela aberta, e na hora em que o app volta para a frente. Para quando o estado é final |
| O Pix ainda não existe | A cobrança é criada por mensagem, logo depois do pedido. O 404 nesse meio é "Gerando o Pix…" |

**A barra de pendência** lê uma tabela do banco local, não a memória. Cada linha tem o tipo (Pix, reserva, passe, fila), o evento, o texto e a hora em que vence, no relógio do servidor. Ela é escrita no mesmo passo que cria a pendência e apagada quando acaba.

Ao abrir o app, `WatchPendingUseCase` mostra o que está no banco e confere cada item com o servidor. O que já acabou sai, dizendo por quê. Sem internet fica o que estava, com o prazo correndo.

## 11. A carteira sem internet

A decisão está no [ADR 0008](../adr/0008-offline-tickets.md). Um banco só, com quatro tabelas:

| Tabela | Guarda | Quem escreve |
|---|---|---|
| `cached_tickets` | Tudo que a tela do ingresso mostra, mais o texto do QR | `TicketRepository` |
| `cached_events` | A última lista de eventos, para a tela de eventos sem internet | `EventRepository` |
| `pending_items` | A barra de pendência (§10) | `PendingRepository` |
| `settings` | Cidade, mapa ou lista, avisos ligados, evento e nome do portão, hora da última atualização | `SettingsRepository` |

**O caminho é um só.** `TicketRepository.watch()` devolve o que está no banco e avisa quando muda. A atualização busca `GET /tickets`, troca as linhas numa transação e guarda a hora. Ela roda ao abrir o app, ao abrir a aba, ao puxar a lista e quando um pagamento é aprovado. Se falhar, a tela continua como estava, com a hora antiga.

**A chave:** 32 bytes no cofre do sistema, com o acesso `first_unlock_this_device` no iPhone, que não vai para outro aparelho pelo backup. No Android o backup do app fica desligado (`allowBackup="false"`). Na partida, em ordem:

1. Lê a chave. Não existe: cria, e apaga o banco que houver, porque ninguém mais o abre.
2. Abre o banco com `PRAGMA key` e confere o `PRAGMA cipher`. Vazio quer dizer que o SQLite sem cifra foi parar no app: a partida falha, em vez de gravar ingresso aberto.
3. Não abriu: apaga e começa vazio. Tudo ali existe no servidor.

**Mudança de tabela** é migração do `drift`, com o esquema de cada versão guardado e testado de uma para a outra, como o Flyway faz no backend.

**O brilho e a tela acesa** são de quem abriu: a tela do ingresso guarda o valor de antes e devolve ao sair, ao ir para segundo plano e se der erro.

## 12. A portaria

```
câmera ──► mesmo QR nos últimos 3 s? ignora
       ──► esperando resposta? ignora
       ──► POST /check-ins (evento, portão, texto do QR)
               ├─ VALID, ALREADY_USED, INVALID ──► cor, palavra e vibração
               └─ 8 s sem resposta ──► SEM RESPOSTA, e a leitura fica anotada
```

- **O app não abre o QR nem confere a assinatura.** Manda o texto e mostra o que o servidor disse.
- **Prazo próprio, de 8 segundos.** Na porta, esperar os 35 s do resto do app é pior que ler de novo.
- **A leitura nunca se repete sozinha.** O servidor marca a entrada na primeira, e a repetição voltaria como JÁ USADO para quem não entrou.
- **A leitura sem resposta fica anotada**, na memória: o texto do QR e a hora em que saiu. Se a leitura seguinte do mesmo QR volta JÁ USADO, com o nome deste portão e uma entrada entre as duas leituras, a tela mostra **CONFIRA** em vez de JÁ USADO. O app não troca para VÁLIDO: dois aparelhos podem ter o mesmo nome de portão, e quem decide é a pessoa.
- **A tela não apaga** enquanto a leitura está aberta, e a câmera desliga em segundo plano.
- **Só o formato QR**, para a câmera não perder tempo com código de barras.
- **403** quer dizer que a conta perdeu o papel: a tela diz isso e volta para a Conta.
