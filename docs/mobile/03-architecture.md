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

**Os repositórios**, um por assunto do servidor: `EventRepository`, `SeatRepository`, `HoldRepository`, `WaitingRoomRepository`, `OrderRepository`, `TicketRepository`, `CheckInRepository`. E os do aparelho: `SessionRepository` (login), `PendingRepository` (§10), `SettingsRepository`.

**Os use cases** são cinco, porque só cinco regras juntam repositórios:

| Use case | Junta |
|---|---|
| `HoldSeatsUseCase` | Passe da fila, reserva e pendência |
| `PlaceOrderUseCase` | Pedido e pendência |
| `WatchPendingUseCase` | Reserva, pedido e fila, na ordem da barra |
| `ScheduleTurnNoticeUseCase` | Fila, ajustes e o aviso do sistema |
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

O ViewModel nasce na rota, dentro de um `ChangeNotifierProvider`, e morre com ela. A View escuta com `ListenableBuilder`, e escuta só o pedaço que muda onde o quadro conta: o relógio e o mapa têm o próprio `Listenable`.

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
