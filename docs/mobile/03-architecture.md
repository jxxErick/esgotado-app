# Esgotado no celular — Arquitetura

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** aprovada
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
| Android | 7.0 (API 24) até a 17 (API 37) | O mínimo do Flutter 3.50. Compila com a 37, uma a mais que o Flutter pede, por causa do pacote dos avisos |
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
| Testes | `mocktail`, `fake_async`, `alchemist`, `integration_test` | [Padrões, §6](04-code-standards.md#6-testes) |

E cinco pequenos, de apoio: `path_provider` (a pasta do banco), `uuid` (a `Idempotency-Key`), `clock` (o tempo falso dos testes), `cupertino_icons` (os ícones do iPhone) e `logging`.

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

**Os use cases** são sete, porque só sete regras juntam repositórios:

| Use case | Junta |
|---|---|
| `FollowLineUseCase` | Fila, evento e pendência: cada resposta da fila atualiza a barra e o aviso da vez |
| `HoldSeatsUseCase` | Passe da fila, reserva e pendência |
| `PlaceOrderUseCase` | Pedido e pendência |
| `CheckPendingUseCase` | Pendência, reserva, pedido, ingressos e fila: o que foi feito do que ficou pela metade |
| `ScheduleTurnNoticeUseCase` | Pendência, ajustes e avisos: um aviso para cada fila em que a pessoa está, se ela quer e o celular deixa |
| `RemindOfEventsUseCase` | Ingressos, ajustes e avisos: o lembrete de cada evento |
| `SignOutUseCase` | Login, ingressos, pendências e avisos: apaga tudo |

Cada um nasce no marco em que passa a ter o que juntar. O `SignOutUseCase` é do A3, porque sair da conta precisa esquecer também a reserva aberta e a escolha; os três da compra são do A4, com a pendência; os da fila e dos avisos, do A6. O plano tinha cinco. O `FollowLineUseCase` apareceu porque a tela da fila, a barra e a reserva fazem a mesma pergunta, e a resposta tem que valer para as três; o do lembrete, porque o ingresso não tem nada a ver com a fila.

## 4. O estado da tela

Cada ViewModel tem **um** estado imutável e um `Command` por ação (o construtor no cabeçalho da classe é do Dart 3.13 para cima). O `Command` e o `Result` são os da documentação do Flutter: ele sabe se está rodando, guarda o resultado e **ignora o segundo toque** enquanto o primeiro não voltou.

```dart
class CheckoutViewModel({
  required final HoldRepository _holds,
  required final PlaceOrderUseCase _placeOrder,
}) extends StateNotifier<CheckoutState> {
  this : super(const CheckoutState());

  late final load = Command1<void, String>(_load);
  late final submit = Command0<Order>(_submit);

  void chooseType(String seatId, TicketType type) =>
      state = state.withType(seatId, type);

  Future<Result<void>> _load(String holdId) async { ... }

  Future<Result<Order>> _submit() => _placeOrder(state.toDraft());
}
```

O `StateNotifier` são poucas linhas nossas em cima do `ChangeNotifier`: guarda o estado, só avisa quando ele muda de verdade e ignora a resposta que chega depois de a tela fechar.

O ViewModel nasce na rota, dentro de um `ChangeNotifierProvider`, e morre com ela. A View escuta com `ListenableBuilder`, e escuta só o pedaço que muda onde o quadro conta: o relógio e o mapa têm o próprio `Listenable`. O que aparece uma vez só, como "C7 acabou de ser reservado", é um campo do estado que a View mostra e devolve com `noticeShown()`.

**Erro é valor, não exceção.** O repositório devolve `Result<T>`: `Ok` ou `Failed`. Os tipos de falha são cinco, e cada um pede uma coisa diferente da tela:

| Falha | Quando | O que a tela faz |
|---|---|---|
| `OfflineFailure` | Uma leitura não chegou ao servidor | Diz "sem internet" e mostra o que tem guardado |
| `NoAnswerFailure` | Uma **escrita** ficou sem resposta. Pode ter acontecido ou não | Pergunta ao servidor antes de tentar de novo (§10, §12) |
| `ServerFailure` | O servidor respondeu com Problem Details | Mostra o `title` e o `detail`, que já vêm em pt-BR; o `type` decide o próximo passo. Traz também o erro de cada campo e o que veio junto, como o `holdId` da reserva aberta |
| `SessionEndedFailure` | O login acabou de vez | Pede para entrar e volta para o mesmo lugar |
| `SignInFailure` | A página de login não abriu, ou o que ela devolveu não serviu. Desistir dela não é falha | Diz que não deu para entrar e deixa tentar de novo |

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
| `/conta`, `/conta/licencas` | T11 e as licenças | Todos |
| `/portaria`, `/portaria/leitura` | T13, T14 | `gate` |

- **Login não é uma rota.** A ação que precisa dele chama `SessionRepository.signIn()`, o navegador abre por cima e, na volta, a ação continua. A pessoa nunca sai da tela em que estava.
- **Só `/portaria` tem guarda de rota**, pelo papel no token. As outras mostram "Entre para ver" no próprio lugar. A guarda é conforto: quem manda é o servidor, que confere o papel de novo.
- **Os parâmetros são conferidos.** `:id` que não é UUID vai para Eventos, e endereço que não existe também. O link pode ter vindo de qualquer lugar.
- **Nenhuma tela conhece endereço.** Ela recebe da rota o que fazer quando a pessoa pede (`onSeeEvents`), e só o `config/router.dart` sabe para onde isso leva.
- **Depois do pedido, `go` e não `push`:** a pilha vira Eventos e Pedido, e voltar não cai num pagamento que já fechou.
- **Na janela larga, a página do evento tem dois lados** ([telas, §11](02-screens.md#11-telas-largas)). Tocar em outro evento é um `go` para o endereço dele, e a página troca só um dos lados, com o `EventViewModel` dele. A lista da aba e a do lado são duas telas com o mesmo `EventsViewModel`, que existe uma vez só no app: o que se procura numa vale na outra.

## 6. Rede

Um `http.Client` embrulha o outro, e cada um faz uma coisa. Trocar o de dentro pelo da demonstração não muda nenhum dos de fora.

```
ApiHttpClient            JSON, e Problem Details virando as falhas do §4
 └─ AuthenticatedClient  só onde precisa de login: põe o token; no 401, renova uma vez e repete
     └─ RetryClient      repete o que falhou
         └─ ServerClockClient    acerta o relógio pelo cabeçalho Date
             └─ DeadlineClient   desiste no prazo, em cada tentativa
                 └─ IOClient     a rede de verdade, ou o DemoHttpClient
```

**O que é aberto a qualquer um vai sem assinatura.** Evento, local, lugares livres e o próprio login não têm por que esperar uma renovação, nem parar quando o login acaba. O que precisa de login, da primeira reserva (A3) em diante, só sai assinado: sem token o pedido nem parte, e no lugar da resposta vem a falha que diz o motivo. É o único ponto em que uma falha é lançada, porque entre dois `http.Client` não há lugar para um `Result`; o `ApiHttpClient` a devolve como valor.

**O que se repete sozinho**, até 2 vezes, em queda de rede, 429 ou 503. Espera o que o `Retry-After` manda (sem ele, 1 s e depois 2 s) mais um sorteio de até 1 s, para os celulares não voltarem todos no mesmo instante. Se o servidor pedir mais de 30 s, o app não repete e mostra a resposta:

| Pedido | Repete? | Por quê |
|---|---|---|
| Todo `GET` | Sim | Não muda nada |
| `POST /holds` | Sim | Vai com a mesma `Idempotency-Key`: o servidor devolve a mesma reserva |
| `POST /orders` | Sim | Uma reserva só vira um pedido; repetir devolve o mesmo |
| `POST /waiting-room/{id}/join` | Sim | Entrar de novo guarda o mesmo lugar, ou devolve o mesmo passe |
| `DELETE /holds/{id}` | Sim | Se a primeira já soltou, vem um 409; o app lê a reserva e vê que ela acabou |
| `POST /check-ins` | **Nunca** | A segunda leitura diz JÁ USADO (§12). A portaria recebe a mesma cadeia com zero repetições |

**Prazos:** 5 s para conectar e 35 s pela resposta. Parece muito, e é de propósito: na abertura das vendas o booking deixa um pedido esperando na porta por até 30 s antes de recusar ([design, §14](../02-design.md#14-prova-de-carga)). Desistir antes só mandaria o mesmo pedido de volta para o fim da fila. Passados 5 s, a tela avisa que está demorando. O prazo vale até o primeiro sinal da resposta. Depois disso, 40 s de silêncio contam como queda: o stream do mapa não tem fim, mas o servidor manda sinal a cada 15 s.

**Escrita com 502 ou 504 também ficou sem resposta** (`NoAnswerFailure`): o gateway desistiu de um serviço que pode ter terminado o trabalho. E nenhum pedido segue redirecionamento, porque o token iria junto.

**O relógio é o do servidor.** O celular pode estar minutos adiantado, e aqui minuto é dinheiro. O app compara o cabeçalho `Date` de cada resposta com a hora local e guarda a diferença. A data vem sem fração de segundo e com a viagem no meio, então ela diz uma faixa, e não uma hora: o relógio só anda quando está fora da faixa, e só até a borda. Assim a contagem na tela nunca treme. Todo prazo (reserva, passe, Pix) é contado na hora do servidor, e o aviso é agendado como "daqui a tanto tempo". O `ServerClock` mora em `domain/models`, porque todas as camadas usam.

**Modelos da API** (`*ApiModel`) espelham o JSON. O repositório converte para o modelo do app. Campo novo no JSON é ignorado; valor novo num enum vira `unknown`, e a tela mostra o texto neutro em vez de quebrar.

## 7. Login

O Keycloak e as contas são os do site. O app nunca vê a senha.

1. `flutter_appauth` abre a página do Keycloak no navegador do sistema, com PKCE. No iPhone, numa janela que não guarda sessão. "Criar conta" abre a mesma página já no cadastro (`prompt=create`).
2. O Keycloak devolve um código para `br.dev.erick.soldout:/login`. Quem troca o código pelos tokens é o app, e não o pacote: assim o prazo, a repetição, o relógio do servidor (§6) e o teste de contrato valem para o login também.
3. O token de acesso, de 15 minutos, fica **só na memória**. O de renovação (`offline_access`) vai para o cofre do sistema, com o nome e o e-mail de quem entrou: o app abre sabendo quem é, mesmo sem internet. Com 30 dias sem abrir o app, o Keycloak encerra, e a pessoa entra de novo.

| Regra | Por quê |
|---|---|
| Renova quando faltam 60 s, ou no 401 | O pedido não perde a viagem |
| Renova uma vez ao abrir, sem segurar a tela | Os 30 dias começam de novo, e um login encerrado no servidor aparece logo |
| Uma renovação por vez; quem chega espera a mesma | Cinco pedidos ao abrir o app não viram cinco renovações |
| Falha de rede na renovação **não** desloga | Sem sinal na porta do show, o login continua valendo |
| Só `invalid_grant` encerra a sessão | É a resposta de quem foi deslogado de verdade |
| `prompt=login` | Quem já entrou no site pelo mesmo navegador cairia direto naquela conta, sem escolher. Assim o Keycloak sempre pergunta |
| Sair apaga o aparelho primeiro, e só depois avisa o servidor | Sem rede, o aparelho já está limpo, e o Keycloak esquece aquele login sozinho em 30 dias |
| Banco novo com credencial velha no cofre: apaga a credencial | O Keychain do iPhone sobrevive à desinstalação |
| Do `id_token`, confere o `nonce`, e não a assinatura | O `nonce` prova que é a resposta deste pedido. A assinatura serve para token que passa por terceiros, e este vem direto do servidor ([OpenID Connect, 3.1.3.7](https://openid.net/specs/openid-connect-core-1_0.html#IDTokenValidation)) |
| O token de renovação não troca a cada uso (*rotation*) | No Keycloak a regra é do realm inteiro, e mudaria o site junto. E uma resposta perdida no caminho deslogaria a pessoa, bem onde o sinal é ruim |

**Entrar no meio de uma ação.** Quem toca em "Entrar na fila" sem login passa pela página, volta para o mesmo lugar, e a ação continua sozinha. Quem desiste volta para onde estava, sem aviso de erro.

**Sair do app e o login do site.** Em outros aparelhos nada muda: a conta continua aberta, no site e no app. No mesmo celular, depende. Se o site já estava aberto na conta quando a pessoa entrou no app, os dois são a mesma sessão no Keycloak, e sair do app encerra os dois. Se ela entrou primeiro no app, cada um tem a sua. No iPhone nunca é a mesma, porque a janela não guarda sessão. Sair do site não encerra o app em nenhum dos casos.

**A volta do navegador, no Android,** depende de duas linhas do `AndroidManifest.xml`, e o `return_address_test.dart` não deixa ninguém desfazê-las:

- **A tela do app não tem `taskAffinity=""`**, que vem no modelo do Flutter. Com ela, a resposta do navegador cai em outra janela, e o login se perde.
- **A tela que recebe a resposta é opaca** (`BackFromLoginTheme`). Com o navegador na frente, o Android pode fechar o app para poupar memória. Na volta, uma tela transparente acorda também a de baixo, que ainda não recebeu nada e conclui que a pessoa desistiu.

Quando o app foi fechado assim, a resposta chega com ele ainda abrindo. O `resume()` do `LoginPageService` pergunta por ela na partida e mais uma vez quando o app chega à frente. A pessoa entra, mas a ação que pediu o login se perdeu com o app.

**No iPhone** o endereço de volta não está registrado no `Info.plist`, embora o pacote peça. Quem abre a página é uma janela do sistema, que entrega a resposta só ao app que a abriu ([Apple](https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession)), e registrar deixaria qualquer página abrir o app por esse endereço. É o primeiro lugar a olhar se a volta falhar num iPhone de verdade (§17).

Os papéis vêm do token de acesso (`realm_access.roles`) e só decidem o que aparece: hoje, a aba Portaria. O app olha de novo a cada renovação do login, e no cofre fica só se a conta é da portaria, para a aba já estar ali quando ele abre.

## 8. O mapa ao vivo

O mapa são duas respostas: a foto (`GET …/seats`) e o stream do que muda (`GET …/seats/stream`, SSE). `SeatRepository.watch(eventId)` entrega as duas como uma coisa só, na mesma ordem que o site já usa:

1. Abre o stream e guarda o que chegar.
2. Busca a foto e aplica o que chegou por cima. Nenhuma mudança cai no vão entre as duas.
3. Caiu, ou ficou 40 s calado: a tela diz "Reconectando…" e o app tenta em 1, 2, 4, 8 segundos, até 30, com um sorteio em cima. Quando volta, busca a foto de novo, porque o que mudou no meio não chega depois.
4. App em segundo plano: fecha o stream. De volta: recomeça do passo 1.

A tela do evento usa o mesmo `watch` para contar os lugares livres de cada setor. **É uma conexão só por evento**, enquanto alguém olha: quem chega depois recebe na hora o que já se sabe. Assim o mapa aberto a partir do evento não busca outra foto nem começa vazio.

O servidor encerra toda conexão aos 30 minutos. Para o app é só mais uma reconexão.

**O SSE é lido sem pacote.** O `SeatStreamService` lê a resposta linha a linha e junta os campos `event` e `data` até a linha vazia. São poucas linhas, com teste para o que costuma quebrar: pedaço cortado no meio de um acento, comentário de sinal de vida e duas mensagens no mesmo pacote.

**A foto é grande.** Um evento de 5.000 lugares tem uns 440 KB de JSON (136 KB comprimidos na rede). Ela vira objeto fora da thread da tela (`Isolate.run`), para não travar a rolagem. O `ApiHttpClient` faz isso com toda resposta a partir de 50 KB.

**O desenho é uma tela só, não 5.000 widgets:**

| Decisão | Por quê |
|---|---|
| Um `CustomPainter` por setor, com uma câmera nossa, a `SeatCamera` | O `InteractiveViewer` do Flutter não deixa parar o mapa de fora, e o toque num mapa que ainda desliza pegaria o assento que estivesse passando. A mesma câmera serve à miniatura e às letras das fileiras, que precisam saber o que está na tela |
| O setor é uma grade: o assento debaixo do dedo sai de uma divisão | Não precisa procurar entre milhares a cada toque |
| Só as fileiras e colunas que aparecem são desenhadas | Com o mapa no tamanho do dedo são de 60 a 100 assentos |
| Os assentos são carimbados, todos numa chamada só | Com o mapa afastado são uns mil na tela, e um por um não cabem no tempo de um quadro |
| Números prontos num cache, e só quando cabem | Texto é o que mais custa desenhar |
| Letras das fileiras e miniatura em camadas próprias | Uma mudança de assento não redesenha o resto |

**Por que carimbar.** A primeira versão desenhava um assento por vez. Com o mapa afastado, pintar um quadro levava até 16 ms no emulador, que usa a placa de vídeo do PC. Num celular, mais lento, dificilmente caberia. Agora o `SeatStamps` desenha os cinco estados numa folha, em sete tamanhos, e carimba todos os assentos dali com um `drawRawAtlas`. São 4 ms. A folha é feita uma vez só, quando o mapa abre. A cada tamanho novo ela saía no meio do gesto, e travava a tela por mais tempo do que economizava. Mais perto que o tamanho do dedo os assentos são poucos, e cada um é desenhado na medida exata. Como se mede e os números estão no [README do app](../../mobile/README.md#medir-o-mapa).

**A escolha convive com o que muda.** Os assentos escolhidos ficam no `SeatRepository`, por evento, enquanto o app está aberto: sair do mapa e voltar não recomeça do zero. A cada mudança, o que deixou de estar livre sai da escolha e vira aviso.

**Menos enquanto a reserva está no caminho.** O stream pode contar que o C7 foi segurado antes de o `POST /holds` responder, e quem segurou foi esta pessoa. Então, do toque em "Reservar" até chegar uma resposta, nada sai da escolha. Depois dela, tudo se acerta: se deu certo, os assentos são da reserva; se alguém chegou antes (`seat-unavailable`), os que não estão mais livres saem com o aviso.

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
- **Um aviso por evento.** O novo substitui o antigo; entrar na vez com o app aberto cancela. Para o celular cada aviso é um número. Ele sai do tipo e do id do evento por uma conta fixa (FNV-1a), porque o `hashCode` do Dart não promete ser o mesmo depois que o app fecha.
- **A hora é a do servidor, e o despertador é o do celular.** Um celular adiantado 3 minutos tocaria antes da vez. O `ServerClock` diz a que horas daquele relógio a hora do servidor chega. O pacote só conhece segundos inteiros e corta o resto, e por isso a hora vai arredondada para cima.
- **Reiniciar o celular não perde o aviso:** o pacote agenda de novo na partida do Android; no iPhone quem guarda é o sistema. O que perde é "Forçar parada", nos ajustes do Android, que cancela tudo do app até ele ser aberto.
- **O passe fica só na memória.** Se o app for fechado, a mesma pergunta traz o mesmo passe de volta enquanto ele valer. No banco fica só a hora em que vence.
- **Quem perdeu a vez e quem nunca entrou recebem o mesmo 404.** A diferença é o app que sabe, pela hora em que o passe vencia, e só ao primeiro ele diz "Seu passe venceu às 10:35".
- **O lembrete do evento** usa a mesma porta de saída, com hora folgada. É refeito a cada mudança na carteira, e o de um ingresso já usado sai.
- **No Android são dois canais**, a vez na fila e o dia do evento, que a pessoa silencia nos ajustes um sem o outro. Um canal silenciado conta como permissão negada.

| Permissão | Quando | Sem ela |
|---|---|---|
| Notificações (iPhone; Android 13 em diante) | No toque em "Avise quando for a minha vez" | Não há aviso. A tela diz a que horas voltar |
| Alarmes e lembretes (vem desligada no Android 14 em diante) | Logo depois, com a explicação | O aviso é agendado sem hora exata e pode atrasar 1 hora ou mais. A tela diz isso |

O app confere as duas toda vez que a tela da fila ou a Conta abre, e quando ele volta para a frente, porque a pessoa pode desligar nos ajustes.

**A escolha tem três respostas**, e não duas: quer, não quer e nunca disse. A vez na fila só toca para quem pediu. O lembrete toca para quem nunca disse, desde que o celular já deixe avisar, e a carteira oferece a quem o celular nunca perguntou. O que aparece na tela não é a escolha, é o que vai acontecer: quem pediu e bloqueou nos ajustes vê a chave desligada.

## 10. A compra e o que ficou pendente

A regra que atravessa tudo: **sem resposta não é erro.** Se a rede cair depois do toque, o servidor pode ter feito a parte dele.

| Passo | O que protege |
|---|---|
| Reservar | A `Idempotency-Key` nasce no toque e vale até chegar uma resposta. Repetir com ela devolve a mesma reserva |
| Outros assentos depois de um pedido sem resposta | São outro pedido, com outra chave. Se o primeiro tinha dado certo, o servidor responde `active-hold` |
| O app foi fechado no meio da reserva | O servidor responde `active-hold` com o `holdId` na próxima tentativa, e a tela oferece continuar |
| A reserva acabou em outro lugar: no site, em outro aparelho, no relógio | O app lê a reserva de novo quando volta para a frente, quando a conexão volta e quando um dos assentos dela muda no mapa. O prazo ele mesmo conta, na hora do servidor |
| Fechar pedido | Uma reserva vira um pedido só. Sem resposta, inteira, meia e cupom ficam travados na tela até o servidor responder, porque ele pode já ter fechado com aquelas escolhas |
| Ver se pagou | Pergunta a cada 2 s com a tela aberta, e na hora em que o app volta para a frente. Para quando o estado é final |
| O Pix ainda não existe | A cobrança é criada por mensagem, logo depois do pedido. O 404 nesse meio é "Gerando o Pix…" |

**A barra de pendência** lê uma tabela do banco local, não a memória. Cada linha tem o tipo (Pix, reserva, passe, fila), o evento, o texto e a hora em que vence, no relógio do servidor. Ela é escrita no mesmo passo que cria a pendência e apagada quando acaba.

**As escolhas do pagamento** (inteira ou meia, Pix ou cartão, cupom) ficam na linha da reserva, porque o servidor só sabe delas quando o pedido fecha. São gravadas a cada toque e somem com a linha: quando a reserva vira pedido, acaba, ou a pessoa sai da conta. O cupom é conferido de novo na volta, como se tivesse sido digitado ali.

Ao abrir o app, a barra mostra o que está no banco e o `CheckPendingUseCase` confere cada item com o servidor. O que já acabou sai, dizendo por quê, e a reserva que virou pedido no site passa a ser o pedido. Sem internet fica o que estava, com o prazo correndo.

| Pendência | Quando pergunta de novo | Quando sai |
|---|---|---|
| Pedido por pagar | A cada 5 s, com a barra à vista | Só quando o servidor diz como acabou: o dinheiro pode ter chegado no último segundo |
| Reserva sem pedido | No fim do prazo dela, porque até lá quem mexe nela é a própria pessoa | No fim do prazo, mesmo sem internet |
| Lugar na fila | Quando o servidor mandou, como na tela da fila | Quando a vez chega e ele vira passe, ou quando a fila fecha |
| Passe | No fim do prazo dele | No fim do prazo, mesmo sem internet, ou quando vira reserva |
| De outra pessoa, ou que o servidor não conhece | | Na hora, sem dizer nada |

Voltar para o app, ou para as abas, também pergunta. Com outra tela por cima, a barra para.

## 11. A carteira sem internet

A decisão está no [ADR 0008](../adr/0008-offline-tickets.md). Um banco só, com quatro tabelas:

| Tabela | Guarda | Quem escreve |
|---|---|---|
| `cached_tickets` | Tudo que a tela do ingresso mostra, mais o texto do QR | `TicketRepository` |
| `cached_events` | A primeira página da lista sem filtro, com a hora em que veio e a cidade que valia, para a tela de eventos sem internet. O que já passou não aparece | `EventRepository` |
| `pending_items` | A barra de pendência e as escolhas do pagamento (§10) | `PendingRepository` |
| `settings` | Cidade, mapa ou lista, avisos ligados, evento e nome do portão | `SettingsRepository`. A hora da última atualização dos ingressos também mora ali, e quem a escreve é o `TicketRepository`, junto com eles |

**O caminho é um só.** `TicketRepository.watch()` devolve o que está no banco e avisa quando muda. A atualização busca `GET /tickets`, troca as linhas numa transação e guarda a hora. Ela roda ao abrir o app e ao voltar para ele, em qualquer aba; ao abrir a aba dos ingressos ou puxar a lista; quando alguém entra na conta; e quando um pagamento é aprovado. Se falhar, a tela continua como estava, com a hora antiga.

**Quem apaga é só o botão de sair.** Ele esvazia a tabela na hora, sem esperar o servidor, e o `PRAGMA secure_delete` escreve zeros por cima do que havia nela. Um login que terminou sozinho não apaga nem esconde nada: a pessoa pode estar na porta. Se quem entrar depois for outra pessoa, a primeira resposta do servidor troca todos os ingressos pelos dela.

**A chave:** 32 bytes no cofre do sistema, com o acesso `first_unlock_this_device` no iPhone, que não vai para outro aparelho pelo backup. No Android o backup do app fica desligado (`allowBackup="false"`), e as `dataExtractionRules` deixam tudo de fora também da cópia de um celular para outro: do Android 12 em diante, os aparelhos de alguns fabricantes [ignoram ali o `allowBackup`](https://developer.android.com/identity/data/autobackup#EnablingAutoBackup). Na partida, em ordem:

1. Lê a chave. Não existe: cria, e apaga o banco que houver, porque ninguém mais o abre.
2. Confere o `PRAGMA cipher`. Vazio quer dizer que o SQLite sem cifra foi parar no app: a partida falha, em vez de gravar ingresso aberto.
3. Passa a chave (`PRAGMA key`) e abre. Não abriu: apaga e começa vazio. Os ingressos voltam do servidor; o que se perde são as preferências.

**Mudança de tabela** é migração do `drift`, com o esquema de cada versão guardado (`test/data/services/database/schemas/`) e testado de uma para a outra, como o Flyway faz no backend.

**O brilho e a tela acesa** valem enquanto um ingresso que ainda serve está aberto. O `ScreenService` acende e devolve ao sair. Em segundo plano ninguém precisa devolver: no Android o brilho é só da janela do app, e no iPhone o próprio pacote guarda o de antes e o põe de volta. Se o aparelho recusar, o ingresso abre do mesmo jeito.

## 12. A portaria

```
câmera ──► mesmo QR, sem ter saído da frente por 3 s (1 s, se ficou sem resposta)? ignora
       ──► esperando resposta? ignora
       ──► POST /check-ins (evento, portão, texto do QR)
               ├─ VALID, ALREADY_USED, INVALID ──► cor, palavra e vibração
               └─ 8 s sem resposta ──► SEM RESPOSTA, e a leitura fica anotada
```

- **O app não abre o QR nem confere a assinatura.** Manda o texto e mostra o que o servidor disse.
- **Prazo próprio, de 8 segundos.** Na porta, esperar os 35 s do resto do app é pior que ler de novo.
- **A rede nunca repete a leitura por conta própria.** O servidor marca a entrada na primeira, e a repetição voltaria como JÁ USADO sem o app saber por quê. Ler de novo pela câmera pode, porque a primeira ficou anotada.
- **A leitura sem resposta fica anotada**, na memória: o texto do QR e a hora em que saiu. Se a leitura seguinte do mesmo QR volta JÁ USADO, com o nome deste portão e uma entrada entre as duas leituras, a tela mostra **CONFIRA** em vez de JÁ USADO. O app não troca para VÁLIDO: dois aparelhos podem ter o mesmo nome de portão, e quem decide é a pessoa.
- **A tela não apaga** enquanto a leitura está aberta, e a câmera desliga em segundo plano.
- **Só o formato QR**, para a câmera não perder tempo com código de barras.
- **Só o que aparece na tela.** A imagem da câmera é maior que a metade onde ela aparece. O app diz ao pacote qual pedaço se vê e, de dois QRs, fica com o mais perto do meio.
- **A câmera é uma peça trocável** (`QrCamera`). Nos testes e na demonstração entram ingressos de exemplo.
- **403 não fecha a tela por si só.** O app renova o login e olha o papel de novo. Se a conta o perdeu, a leitura fecha, a Conta abre e diz por quê. Se não, o motivo do servidor aparece em SEM RESPOSTA.
- **Vibrar e abrir os ajustes são pedidos nossos ao Android** (`PhoneCalls.kt`). O Flutter só tem o toque de tecla, fraco para quem está olhando para as pessoas. O nosso vai como o de um alarme: sem dizer para que serve, o curto do VÁLIDO também era tomado por toque de tecla, e sumia em quem desligou a vibração do teclado. No iPhone bastam o Flutter e o endereço `app-settings:`.

## 13. Segurança

Os grupos são os do [OWASP MASVS](https://mas.owasp.org/MASVS/), a lista que o mercado usa para apps. O de resistência a engenharia reversa fica de fora: o app não tem segredo que valha esconder.

| Grupo | Regra | Teste |
|---|---|---|
| Rede | Só HTTPS. `http://` vale para `localhost` e mais nada: ali o pedido não sai do cabo. O próprio app confere, porque as conexões do Dart não passam pelo bloqueio que o Android e o iOS fazem | `AppConfig` recusa cada combinação proibida |
| Login | Navegador do sistema e PKCE. Outro app pode registrar o mesmo endereço de volta e receber o código, mas sem o verificador do PKCE ele não serve ([RFC 8252](https://www.rfc-editor.org/rfc/rfc8252#section-8.1)) | Testes do `KeycloakSessionRepository` contra um Keycloak de mentira, e o contrato com as respostas gravadas do de verdade; a página é conferida no emulador, com a stack no ar |
| Armazenamento | Renovação do login, nome, e-mail, se a conta é da portaria e a chave do banco no cofre; ingressos no banco cifrado; o token de acesso, o passe e as leituras sem resposta só na memória | O arquivo do banco não contém o texto do QR, e nenhuma tabela guarda quem entrou |
| Criptografia | Nada escrito à mão: AES do Keystore e do Keychain, cifra do SQLite3MultipleCiphers | O `PRAGMA cipher` conferido na partida |
| Privacidade | Log nunca leva token, e-mail, Pix ou QR, e não existe na versão final. Nenhum pacote de análise ou propaganda | Um interceptador nos testes procura esses textos no log |
| Plataforma | O link que abre o app só navega: nunca compra, reserva ou sai da conta sozinho | Rota com `:id` inválido vai para Eventos |
| Código | Versões travadas no `pubspec.lock`, com o Dependabot olhando toda semana | CI |

**O app não tem segredo.** Tudo que vai dentro de um APK pode ser lido, então o cliente do Keycloak é público, e o endereço do servidor também.

**Um risco aceito.** Sem o `taskAffinity=""` (§7), outro app instalado no celular poderia abrir uma tela por cima da nossa, no lugar dela, e tentar enganar a pessoa. O Android corrigiu isso no próprio sistema [a partir do 11](https://developer.android.com/privacy-and-security/risks/strandhogg), e o risco fica nos aparelhos do 7 ao 10. Com a linha, o login se perde na volta. E o nosso app nunca pede senha: uma tela que pedisse já seria estranha.

**O papel no app é conforto.** Mostrar a aba Portaria depende do token; ler um ingresso depende do servidor, que confere o papel de novo.

**A câmera só liga na tela da leitura**, e a permissão é pedida ali, na primeira vez. Nenhuma imagem é gravada nem sai do aparelho: o que vai ao servidor é o texto do QR.

## 14. Ciclo de vida e ambientes

O sistema tira o app da frente a qualquer hora, e o Android ainda o mata sem avisar.

| Tela | Em segundo plano | De volta | Depois de morto |
|---|---|---|---|
| Evento | Fecha o stream | Reabre e busca a foto | Abre na lista |
| Mapa | Fecha o stream | Reabre e busca a foto | Assento só escolhido se perde; reservado, não |
| Página de login | O navegador está na frente | Dentro da conta, na mesma tela, e a ação continua | Dentro da conta, na lista de eventos (§7) |
| Fila | Para de perguntar | Pergunta na hora | A barra de pendência e o aviso continuam |
| Pedido | Para de perguntar | Pergunta na hora | Pela barra, no mesmo pedido |
| Ingresso | Devolve o brilho | Brilho no máximo, e os ingressos são pedidos de novo | Abre do banco |
| Portaria | Desliga a câmera | Liga | Evento e portão lembrados |

São dois apps do mesmo código (*flavors*), para caberem juntos no celular:

| | Esgotado | Esgotado Demo |
|---|---|---|
| Entrada | `lib/main.dart` | `lib/main_demo.dart` |
| Identificador | `br.dev.erick.soldout` | `br.dev.erick.soldout.demo` |
| Fala com | O servidor em `SITE_URL` | Ninguém: um servidor de mentira dentro do app |
| Serve para | Uso de verdade | APK público, jornadas do CI e prints das telas |

**No celular ligado ao PC**, a stack roda no computador e o celular a alcança com `adb reverse tcp:8040 tcp:8040`. O endereço precisa ser `http://localhost:8040` dos dois lados, porque é o emissor que o Keycloak escreve no token, e o servidor recusa outro.

**O APK público vai direto do GitHub para o celular.** Por isso ele é um só para qualquer aparelho, dos antigos de 32 bits ao emulador. O Android escolhe o processador pelas bibliotecas que acha no APK, e as dos pacotes vêm para todos: sem a nossa ao lado delas, o app instala e fecha ao abrir. O CI confere as três. Elas vão comprimidas, porque não há loja no caminho para fazer isso, e o download cai pela metade. A chave que assina é a de depuração da máquina que o compilou: para trocar de versão, primeiro se desinstala a de antes.

**A demonstração troca só três peças:** o `http.Client` de dentro (§6), o serviço de login e a câmera da portaria, porque ninguém aponta o celular para ele mesmo. Tela, regra, repositório, repetição de pedido, leitura do SSE e banco são os mesmos. Um botão na aba Conta corta a internet dela: nem o servidor de mentira responde mais, inclusive depois de fechar e abrir o app, até alguém ligar de novo. Outro chama uma multidão: todos querem lugar ao mesmo tempo, a começar pelos melhores, e em cerca de um minuto o evento que está na tela esgota. Fechar e abrir o app devolve os lugares. Um terceiro troca a cliente por quem trabalha na portaria: os ingressos que ela tem para o evento são os primeiros a ser lidos, e na carteira dela aparecem como usados. O `DemoHttpClient` responde às mesmas rotas, com os mesmos JSON que a API de verdade devolveu, e simula a fila andando, alguém pegando o seu assento, o Pix aprovado e o ingresso já usado. O teste de contrato compara os dois formatos, para a demonstração não virar ficção.

**O Pix dela também espera a pessoa.** No app de verdade, o banco simulado é uma página do site; a demonstração não tem site, então traz a `DemoBankPage`, que abre por cima e paga direto no servidor de mentira. É o único lugar com cores fora do tema, de propósito: é para parecer outro app.

## 15. O que o backend precisa

| O quê | Para quê | Quando |
|---|---|---|
| Cliente `soldout-mobile` no Keycloak: público, PKCE S256, volta para `br.dev.erick.soldout:/login`, com `offline_access` | Login do app | **v1**, no `infra/keycloak/realm-soldout.json` |
| Um script que põe esse cliente num realm que já existe | O Keycloak só importa o `realm-soldout.json` quando o realm ainda não existe | **v1**, no `scripts/add-mobile-client.mjs` |
| `SITE_URL` pública no `docker-compose.yml` | Hoje `http://localhost` está fixo em quatro lugares. Celular fora do cabo precisa de um endereço com HTTPS | Com um servidor de verdade |
| Se ainda há lugar, na lista de eventos | O canhoto preto de esgotado, na T1. Hoje só a página do evento sabe: quem conta os lugares é o booking, e a lista vem do catálogo | Depois |
| A duração do passe na resposta da fila | O texto do aviso ([ADR 0009](../adr/0009-local-turn-notice.md)) | Depois |
| Um id por leitura no `POST /check-ins` | Repetir a mesma leitura devolveria a mesma resposta, e o CONFIRA (§12) deixaria de existir | Depois |
| Aparelhos cadastrados e a mensagem "o lote entrou" | Push (RFM28) | Backlog |
| Chave pública dos ingressos e entrada de check-ins atrasados | Portaria sem internet (RFM23) | Backlog |
| Excluir a conta | RFM30 | Se for para as lojas |

Nenhum microsserviço muda na v1.

## 16. Se um dia for para as lojas

Não está no plano. Fica escrito para ninguém descobrir no fim.

| | App Store | Google Play |
|---|---|---|
| Conta | US$ 99 por ano | Conta de desenvolvedor, com identidade verificada |
| Antes de publicar | Revisão da Apple. TestFlight para os testes | Conta pessoal nova: 12 pessoas testando por 14 dias seguidos ([regra](https://support.google.com/googleplay/android-developer/answer/14151465)) |
| Excluir a conta (RFM30) | Dentro do app ([5.1.1](https://developer.apple.com/app-store/review/guidelines/#5.1.1)) | Dentro do app e também num endereço na web ([regra](https://support.google.com/googleplay/android-developer/answer/13327111)) |
| Pagamento | Pix e cartão direto, sem a comissão da loja: ingresso é serviço usado fora do app ([3.1.3(e)](https://developer.apple.com/app-store/review/guidelines/#3.1.3)) | Igual: a cobrança da loja é proibida para ingresso de evento ([regra](https://support.google.com/googleplay/android-developer/answer/9858738)) |
| Também pede | Política de privacidade no app e na loja; uma conta que o revisor consiga usar | Política de privacidade e o formulário de dados |

E, antes de tudo isso, um servidor de verdade: domínio com HTTPS, o Keycloak exigindo HTTPS (`sslRequired`) e uma chave própria para assinar o app, fora do repositório.

**APK fora da loja.** Desde 30/09/2026 o Android confere, no Brasil, se quem fez o app é um desenvolvedor verificado, começando pelas lojas grandes. Em 2027 isso vale para todo app em aparelho certificado ([calendário](https://developer.android.com/developer-verification/guides)). Instalar pelo cabo continua igual. Para outras pessoas baixarem a demonstração pelo GitHub sem passos a mais, vai ser preciso um registro. Existe um limitado, para até 50 aparelhos, que não confere identidade.

## 17. Riscos e limites

| Risco | O que fazer |
|---|---|
| Problema que só aparece no iPhone, sem iPhone nem Mac na mesa | Jornadas e prints no simulador a cada push. De Swift nosso existe uma linha só, a que entrega ao app o toque num aviso |
| O mapa de 5.000 lugares não chegar a 16 ms num celular mediano | Medir no marco do mapa, antes de construir por cima dele. O plano B está no §8 |
| Fabricante que mata alarmes para poupar bateria | A tela da fila diz a hora da vez e não promete o que não controla |
| Pacote que ainda usa o Material antigo | O Flutter tem uma ponte para isso (`MaterialUiCompatibilityBridge`). A lista de pacotes é curta de propósito |
| App antigo instalado e API nova | Campo novo é ignorado e valor desconhecido tem texto neutro. A API só ganha campos; não tira nem muda os que existem |
| Emulador do CI lento ou instável | Só quatro jornadas rodam nele. O resto é teste de unidade e de tela, sem aparelho |
| O login de verdade não roda no CI, porque a stack inteira não cabe ao lado do emulador | Conferir no PC, no fim de cada marco que mexe nele. As jornadas do CI usam a demonstração |
| O login com o Keycloak nunca foi feito num iPhone: a demonstração entra sem abrir página | A janela do sistema, a volta para o app e a troca do código são provadas no simulador a cada push, com uma página de mentira no lugar do Keycloak (TA4.7). Falta fazer com o de verdade, no primeiro iPhone que aparecer. Até lá, não dizer que funciona com ele |
| Ninguém tocou ainda em "Permitir" num iPhone, nem abriu o app por um aviso: as duas coisas são do sistema, e de dentro do app não se alcançam | O teste do simulador agenda um aviso silencioso, que dispensa a permissão, e confere a hora e o texto. A janela da permissão sai na foto. O resto fica para o primeiro iPhone que aparecer, e até lá não dizer que funciona nele |
| A câmera da portaria nunca leu a tela de outro celular: o emulador lê cartazes numa sala de mentira e não tem lanterna, e o simulador do iPhone nem câmera tem | O caminho inteiro, da câmera ao servidor, se confere no emulador ([04 §6](04-code-standards.md#6-testes)). Faltam o brilho, o reflexo, o foco e a lanterna, no primeiro celular que aparecer. Até lá, não dizer que lê num iPhone |
| "Criar conta" com alguém já dentro do site, no mesmo navegador do Android: o Keycloak recusa e diz que há outro usuário autenticado | Sair do site naquele navegador, ou usar "Entrar", que deixa recomeçar com outra conta. No iPhone não acontece, porque a janela não guarda sessão |
| A demonstração se afastar da API | As respostas dela são gravadas da stack de verdade e comparadas no teste de contrato |
