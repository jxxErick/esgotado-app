# Esgotado no celular — Padrões de código

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** aprovada
> **Base:** [03-architecture.md](03-architecture.md) e o [ADR 0007](../adr/0007-official-flutter-layers.md) · **Próximo:** [05-todo.md](05-todo.md)
>
> O que os [padrões do projeto](../04-code-standards.md) dizem sobre clean code (§4) e Git (§9) vale aqui também. Este documento traz só o que é do app.

---

## 1. Pastas

### 1.1 O projeto

```
mobile/
├── lib/
│   ├── main.dart               o app de verdade
│   ├── main_demo.dart          a demonstração, com o servidor de mentira
│   ├── app.dart                tema, idioma e rotas ligados
│   ├── config/                 endereço do servidor, dependências e rotas
│   ├── data/
│   │   ├── services/           toda porta de saída
│   │   │   ├── http/           a família de clientes que se embrulham
│   │   │   └── database/       o banco e as tabelas do drift
│   │   ├── repositories/       toda fonte da verdade
│   │   └── models/             o espelho do JSON da API
│   ├── domain/
│   │   ├── models/             o que as coisas são
│   │   └── use_cases/          regra que junta repositórios
│   ├── ui/
│   │   ├── core/               theme/, widgets/, o Command e o StateNotifier
│   │   └── features/
│   │       ├── events/         T1, T2, T3
│   │       ├── seats/          T4, T5
│   │       ├── waiting_room/   T6
│   │       ├── checkout/       T7
│   │       ├── orders/         T8, T12
│   │       ├── tickets/        T9, T10
│   │       ├── account/        T11
│   │       ├── gate/           T13, T14
│   │       └── pending/        a barra de pendência
│   └── demo/                   só o main_demo.dart enxerga
├── test/                       a mesma árvore de lib/, mais:
│   ├── architecture/           as regras do §2
│   ├── contract/               o que o app espera da API, cobrado dela e da demonstração
│   ├── fakes/                  um repositório falso para cada interface
│   └── fixtures/               respostas gravadas da API
├── integration_test/           as jornadas que rodam de dentro do app (§6)
├── tool/                       o que ajuda a conferir: o piso de cobertura, a medida do mapa
└── android/  ios/              só configuração; no Android, também quem conta que o TalkBack está ligado (§6)
```

### 1.2 O que entra em cada pasta

| Pasta | O que entra | Nome |
|---|---|---|
| `data/services/` | Uma classe por porta de saída (API, stream, cofre, avisos, login, leitor de tela). Sem estado, sem regra | `*Service` |
| `data/services/http/` | Os clientes HTTP do [§6 da arquitetura](03-architecture.md#6-rede), e a interface que eles pedem | `*Client`; `AccessTokenSource` |
| `data/services/database/` | O banco do `drift` e as tabelas | `AppDatabase`; tabela no plural |
| `data/repositories/` | A interface e a implementação, em arquivos separados. A implementação diz como faz | `TicketRepository`; `CachedTicketRepository`; e o `SessionReader` (§3) |
| `data/models/` | O JSON como ele vem | `*ApiModel` |
| `domain/models/` | Imutáveis, com nome do negócio. Aqui moram também o `Result`, as falhas e o `ServerClock`, o único que muda por dentro | Substantivo (`Hold`, `Seat`) |
| `domain/use_cases/` | Uma regra, um método `call` | `*UseCase` |
| `ui/features/*/view_models/` | O ViewModel e o estado dele | `*ViewModel`, `*State` |
| `ui/features/*/views/` | A tela, as folhas e as peças que só ela usa | `*Screen`, `*Sheet`, ou o nome da peça |
| `ui/core/widgets/` | Peça usada por duas funcionalidades ou mais | O nome da peça (`TicketStub`) |
| `config/` | Quem monta o app: `AppConfig`, a partida (`start_app.dart`), o banco e a chave dele (`storage.dart`), a cadeia HTTP (`network.dart`), dependências, rotas | |

Em `data/` e `domain/` cada pasta guarda **todas** as classes daquele tipo, sem subpasta por assunto. As exceções são as duas famílias de `services/`. **Não existem** `utils/`, `helpers/`, `common/` nem `shared/`.

Os nomes do negócio são os do backend: `Hold`, `WaitingRoom`, `CheckIn`, `SeatStatus`. Quem lê os dois lados não traduz nada.

## 2. Regras que o teste confere

O `test/architecture/architecture_test.dart` lê os `import` e os nomes de todo arquivo de `lib/`. Não precisa de pacote e roda junto com os outros testes.

| # | Regra |
|---|---|
| M1 | Todo arquivo está numa pasta da árvore do §1.1. Na raiz de `lib/`, só os três de lá |
| M2 | O nome do arquivo e o da classe terminam como manda a tabela do §1.2 |
| M3 | `domain/models` só importa Dart puro (e `clock`, `collection`, `freezed_annotation` e `meta`, que também são). `domain/use_cases` importa também as interfaces de repositório |
| M4 | `views` importa o ViewModel da própria funcionalidade, `ui/core` e `domain/models`. Nunca `data/` |
| M5 | `view_models` não importa widget, serviço nem implementação de repositório. Do Flutter, só o `foundation`; de `ui/core/`, só o `Command` e o `StateNotifier` |
| M6 | Uma funcionalidade não importa outra. O que as duas usam vai para `ui/core/` |
| M7 | Um repositório só importa outro para implementar a interface dele. Se precisa juntar dois, é um use case |
| M8 | Implementação de repositório só é importada por `config/` |
| M9 | `demo/` só é importado pelo `main_demo.dart` |
| M10 | Sem `print`. A hora do aparelho só é lida dentro do `ServerClock`; o resto do app pergunta a ele. A demonstração tem relógio próprio, porque ali ela é o servidor |
| M11 | Ninguém importa o que está acima: `data/` não vê `ui/` nem `config/`, serviço não vê repositório, e `ui/core/` não vê funcionalidade nem `data/` |

```
views ──► view_models ──► use_cases ──► repositories (interface)
              │                              ▲
              └──────────────────────────────┤
                              implementação ─┴──► services ──► rede, banco, aparelho
              (todos podem usar domain/models)
```

## 3. SOLID no app

### S — Responsabilidade única

| Classe | O único motivo para mudar |
|---|---|
| `TicketsScreen` | Como a carteira aparece |
| `TicketsViewModel` | O que ela mostra em cada situação |
| `CachedTicketRepository` | De onde vem o ingresso e quando atualizar |
| `BookingApiService` | O formato HTTP do booking |
| `HoldSeatsUseCase` | A ordem entre passe, reserva e pendência |

### O — Aberto para extensão, fechado para modificação

Cada cliente HTTP embrulha o próximo e cuida de uma coisa. Comportamento novo é classe nova, e as outras não mudam:

```dart
http.Client buildClient({
  required http.Client network, // IOClient, or the demo's
  required ServerClock clock,
  AccessTokenSource? tokens, // none for what is open to anyone
  int retries = 2,
  Duration answerWithin = const Duration(seconds: 35),
}) {
  final client = RetryClient(
    ServerClockClient(
      clock: clock,
      inner: DeadlineClient(answerWithin: answerWithin, inner: network),
    ),
    retries: retries,
    when: _isBusy,
    whenError: (error, _) => isNetworkError(error),
    ...
  );
  return tokens == null
      ? client
      : AuthenticatedClient(tokens: tokens, inner: client);
}
```

A portaria recebe a mesma cadeia com `retries: 0` e 8 segundos de prazo: uma leitura não pode se repetir escondida nem segurar a porta.

### L — Substituição de Liskov

A demonstração entra no lugar da rede de verdade sem ninguém perceber. Para isso não ser só promessa, as respostas dela e as gravadas da API passam pelo **mesmo** teste:

```dart
void soldoutApiContract(http.Client Function() client) {
  test('gives the ticket everything the wallet shows', () async { ... });
  test('answers active-hold with the hold to go back to', () async { ... });
}

void main() {
  group('the real API, as recorded,', () => soldoutApiContract(RecordedHttpClient.new));
  group('the demo', () => soldoutApiContract(DemoHttpClient.new));
}
```

Além disso, cada pedido gravado é feito também à demonstração, e a resposta dela tem de ter os mesmos campos, com os mesmos tipos, nem um a mais.

### I — Segregação de interfaces

Muita tela só quer saber quem entrou. Fazer entrar e sair é de menos gente, e o token só interessa à rede. Uma classe implementa as três interfaces, e cada lado vê a que usa:

```dart
abstract interface class SessionReader {
  ValueListenable<Session?> get session;
}

abstract interface class AccessTokenSource {
  Future<Result<String>> freshToken({String? refused});
}

abstract interface class SessionRepository implements SessionReader {
  Future<Result<bool>> signIn(SignInPage page); // false: gave up
  Future<void> signOut();
}

class KeycloakSessionRepository(...) implements SessionRepository, AccessTokenSource { ... }
```

### D — Inversão de dependência

| Quem usa | Depende de | Implementação |
|---|---|---|
| `TicketsViewModel` | `TicketRepository` | `CachedTicketRepository` |
| `ScheduleTurnNoticeUseCase` | `NoticeRepository` | `LocalNoticeRepository`; um dia, a do push |
| `AuthenticatedClient` | `AccessTokenSource` | `KeycloakSessionRepository` |

Só o `config/` conhece a coluna da direita.

## 4. Dart

1. **Construtor no cabeçalho** (Dart 3.13 em diante), com os campos `final`. O construtor à moda antiga fica para quando o cabeçalho não dá conta.
2. **Imutável por padrão.** `freezed` nos estados e nos modelos que precisam de `copyWith` e igualdade. Lista que sai de uma classe sai imutável.
3. **`sealed` com `switch` sem `default`** para falhas e estados. Caso novo quebra a compilação em todo lugar que esqueceu dele.
4. **Enum que vem da API tem `unknown`.** O servidor pode ganhar um valor antes de o app ser atualizado.
5. **Dinheiro é `Money`, em centavos inteiros.** O app soma só para mostrar a escolha no mapa; o total que vale vem do servidor.
6. **Hora em UTC no modelo**, e na hora do aparelho só na tela, como no site.
7. **Nada de `!` nem `dynamic`.** `late` só para os `Command` e para o que nasce no `initState`.
8. **Quem abre fecha:** assinatura, timer e controller acabam no `dispose`. Depois de um `await`, a View confere `context.mounted`.
9. **Erro volta como `Result`.** `try` e `catch` ficam nos serviços e nos repositórios; `catch` sem tipo não entra.
10. **Comentário** curto, em inglês, só o porquê.

## 5. Telas

- **A View não decide nada.** Lê o estado, desenha, chama um `Command`. Sem conta, ordenação ou pedido dentro do `build`.
- **Peça é classe, não função que devolve widget.** Arquivo de tela com mais de 200 linhas pede para ser dividido.
- **Cor, letra, espaço e tempo saem do tema** (`ui/core/theme/`), com os nomes do [DESIGN.md](DESIGN.md). Número solto na tela não passa na revisão.
- **O que muda entre iPhone e Android mora em `ui/core/widgets/`**, em peças `Adaptive*`. Nenhuma tela pergunta em que sistema está.
- **Todo toque tem nome e tamanho:** `Semantics` e o alvo mínimo do sistema.
- **Texto em pt-BR direto na View**, como no site. Os textos do próprio Flutter ("Voltar", "Guia 1 de 3") vêm em português do `material_ui`.
- **O Material e o Cupertino vêm de `material_ui` e `cupertino_ui`.** Os de dentro do Flutter estão obsoletos, e o lint acusa.

## 6. Testes

| Tipo | O que prova | Onde roda |
|---|---|---|
| Unidade | View models, use cases, repositórios, leitura do SSE, relógio, prazos (`fake_async`) | Todo push |
| Contrato | As respostas gravadas da API e as da demonstração, com o login e o ao vivo, viram os mesmos modelos (§3) | Todo push |
| Tela | Cada estado que o [02-screens.md](02-screens.md) lista passa pelo `testForEveryone`: os dois sistemas, um celular pequeno em pé e deitado, tablet de 600 e de 840 dp, letra em 200%, alvo, nome, contraste e aviso falado | Todo push |
| Imagem (`alchemist`) | Canhoto, senha da fila, assentos e respostas da portaria | Todo push |
| Banco | A migração de cada versão para a seguinte, e o arquivo ilegível sem a chave | Todo push |
| Arquitetura | O §2 | Todo push |
| Configuração | O que nenhum compilador confere: a volta do login, o backup desligado e o que os avisos pedem do Android e do iPhone | Todo push |
| Jornada | As quatro abaixo, com a demonstração | Emulador e simulador, no CI |
| Medida | Fluidez do mapa, com o `tool/measure_map.dart`, e tempo de partida (RNFM06 e RNFM07) | À mão, num Android de verdade |

**As jornadas:**

1. **Comprar:** entra na fila, liga o aviso, chega a vez, dois assentos, Pix, aprovado, ingresso na carteira.
2. **Sem internet:** com os ingressos guardados e a rede cortada, abre o QR; os eventos mostram a última lista.
3. **O app morreu no meio:** reserva, o app começa do zero com o mesmo banco, a barra leva de volta ao pagamento.
4. **Portaria:** VÁLIDO, a segunda leitura JÁ USADO, e a leitura sem resposta que vira CONFIRA.

**Cada sistema faz a jornada do seu jeito.** No Android, o roteiro das fotos (`scripts/photograph-mobile.mjs`) toca na tela por fora, como uma pessoa, e mata o processo de verdade (`am force-stop`) antes de abrir o app de novo. É ele também que responde às janelas do sistema: a permissão dos avisos, do Android 13 em diante, e a dos alarmes, do 14 em diante. Na primeira jornada ele guarda o celular: fecha o app como o Android fecha quando falta memória (`am kill`), apaga a tela e só continua pelo aviso que chegar. No iPhone, nada de fora toca na tela. Quem toca é o próprio app, com o `integration_test` do Flutter, e morrer ali é montar tudo outra vez, só com o que ficou gravado no aparelho. O `scripts/run-mobile-journeys.mjs` roda esse teste no simulador e guarda as fotos, que é o app quem tira: o Mac do CI leva de segundos a minutos para fotografar a tela, e o que era para sair na foto já teria passado.

**Sem internet, na demonstração, é um botão** da aba Conta, que as jornadas tocam como qualquer pessoa. O modo avião não serviria: a demonstração não usa a rede do celular, e perguntar ao sistema se há uma engana. O emulador em modo avião continua com o endereço de antes, e logo depois de ligar passa uns segundos sem nenhum. O modo avião de verdade se confere à mão, com o app real e a stack no ar.

**O login no iPhone** também passa por ali, porque a demonstração entra sem abrir página. Um servidor dentro do próprio teste faz o papel do Keycloak: a página dele aparece na janela do sistema, espera a foto e volta sozinha para o app, que troca o código pelo login como faria com o verdadeiro. Essa janela o app não enxerga, então a foto dela é da tela inteira, e o teste só continua quando ela fica pronta.

**O aviso no iPhone** tem um teste à parte, porque a janela da permissão é do sistema, e de dentro do app ninguém toca nela. O iPhone aceita um aviso silencioso sem perguntar nada: o teste agenda um e confere que ele chegou na hora, com o texto certo. A janela de verdade é a última coisa que as jornadas abrem, só para a foto, e fica lá.

**A câmera se confere à mão, no emulador.** Nos testes e na demonstração, o QR vem de uma peça de mentira. O caminho inteiro, da câmera ao servidor, só passa no app de verdade com a stack no ar. Para isso o emulador tem uma sala com dois cartazes, e cada um pode ser o QR de um ingresso comprado ali:

```bash
emulator -avd <nome> -camera-back virtualscene -virtualscene-poster wall=ingresso.png
adb emu automation play "$ANDROID_HOME/emulator/resources/macros/Walk_to_image_room"   # anda até os cartazes
adb emu virtualscene-image wall outro.png                                              # troca o da parede
```

A resposta que se perde no caminho sai de um proxy entre o app e a stack, que entrega a leitura ao servidor e guarda a resposta para si. A lanterna fica de fora, porque essa câmera não tem uma.

O `patrol`, que toca em janelas do sistema, estava nos planos e não entrou. No Android, quem toca nelas é o roteiro das fotos. No iPhone são duas: a do login não pergunta nada, porque não guarda sessão, e sobra a dos avisos. Por ela, o `patrol` pediria um alvo de teste escrito à mão no projeto do Xcode, sem um Mac para conferir.

**Falso, não mock.** Cada interface de repositório tem um falso em `test/fakes/`, com comportamento de verdade e memória. `mocktail` só para classe de pacote que não dá para trocar de outro jeito.

**As respostas gravadas** saem da stack local, com `node scripts/record-mobile-fixtures.mjs`. Ele publica uns eventos em João Pessoa, faz ao servidor os pedidos que o app faz e guarda cada resposta em `test/fixtures/`. Para ter o que ouvir no stream dos assentos, segura um lugar como o cliente de demonstração e solta logo depois. Grava também o login desse cliente, a renovação, a saída e uma recusa do Keycloak. Da reserva grava cada resposta que o app precisa entender: a que deu certo, a mesma chave outra vez, e cada recusa. Uma delas pede um assento já vendido, então na primeira vez ele compra um ingresso. Do ingresso comprado grava o que a carteira recebe. Da portaria grava cada leitura: a que deixa entrar, a segunda do mesmo ingresso, a de outro evento, a do QR que não é nosso e cada recusa a quem lê. Como um ingresso só entra uma vez, cada gravação gasta dois de um evento que ele publica para o dia seguinte. Nenhum token vai para o arquivo, nem o texto do QR, que abre a porta: cada um vira um nome (`refresh_token-1`), e do `id_token` fica o que ele diz, aberto. Os ids são renumerados, então gravar de novo só muda o que mudou na API, e isso aparece no diff.

**Os testes usam letra de verdade.** Sem ela, o `flutter_test` desenha um quadrado no lugar de cada letra, bem mais largo, e um título que cabe no celular não caberia no teste. A Archivo sai dos `assets`, e a Roboto faz o papel da letra dos dois sistemas.

**O banco, os isolates e a rede não seguem o relógio do teste.** Quem passa por eles espera com o `settleForReal` ou o `waitFor` (`test/config/real_time.dart`). Prazo e reconexão são testados com o relógio parado (`fake_async`), sem esperar de verdade.

**O teste vale em qualquer fuso.** O CI está em UTC, e o PC, três horas atrás. Num teste, as horas são todas em UTC ou todas do aparelho, nunca misturadas. Com elas em UTC, a que aparece na tela sai do `hourWords`, como na própria tela. Uma hora do aparelho no meio das outras fazia uma reserva vencer só no CI, e lá o teste nunca terminava.

**O contraste é medido por um teste nosso** (`ReadableText`). O do `flutter_test` procura na tela o texto do leitor de tela, então pula os títulos em maiúsculas, e mede a borda cinza das letras finas.

**O que o leitor de tela emoldura também** (`EachOnItsOwn`). O Flutter pode juntar um texto ao que está em volta dele, e aí a moldura do leitor abraça os botões vizinhos como se fossem a mesma coisa. Com o que ele diz sozinho, como "Reconectando…", é pior: qualquer toque em volta repete o aviso. Nos dois casos, o texto precisa de um `Semantics(container: true)`. O nome de uma janela fica de fora da regra: ele é falado quando ela abre, e o leitor não para nele.

**O que o leitor de tela diz sozinho, ele diz quando muda** (`SaidOnce`). Uma região sempre viva é falada de novo cada vez que uma pergunta fecha por cima dela, mesmo que já não seja verdade: depois de soltar o assento, o TalkBack ainda dizia "guardado para você". O que muda embaixo de uma pergunta, ou de outro app, espera a página voltar e o leitor dizer onde está. E de duas novidades que chegam juntas o TalkBack pode falar uma só: ao fechar a folha dos alarmes, a fila que tinha andado calava o "Aviso ligado". Por isso a resposta ao que a pessoa fez (`isAnswer`) vem um segundo depois das outras.

**O que muda mais rápido do que a voz não entra na fila dela.** O TalkBack diz as novidades uma por uma, até o fim, e um lugar na fila virtual leva quase dez segundos para ser dito. Perto da vez eles chegam a cada poucos segundos: com a tela de assentos já aberta, ele ainda lia os números velhos, e o "Chegou a sua vez" esperava atrás deles. Agora, com dois minutos ou menos, ele diz "Falta pouco" com o lugar, uma vez, e se cala até a vez. Pelo mesmo motivo, uma fileira esgotada que ganha um lugar de volta não se anuncia: só o toque da pessoa é novidade.

**E o que pisca espera se firmar** (`flickers`). No fim de uma venda, um lugar volta e some em meio segundo, e o TalkBack pula a frase igual a uma que ainda está na fila: depois de três idas e vindas, ele terminava em "Escolha seus assentos" com o evento esgotado. Agora essa situação só é dita quando fica quatro segundos sem mudar, e se não for a que a pessoa já conhece.

**E o teste ouve como o Android** (`ListeningReader`). Ele só fala o texto que muda enquanto a região está viva. Reavivar a região depois, com o texto já trocado, não diz nada, e o teste que só olhava a marca passava com o celular mudo. O texto que esperou a sua hora muda nela, por um espaço que ninguém vê nem ouve.

**Duas telas seguidas não têm o mesmo nome.** O Android só fala o nome da tela quando ele muda. Os assentos abriam com o título do evento, que era o da tela de trás, e o TalkBack dizia só "Voltar". O `name` da `AdaptiveBar` é o nome para quem ouve.

**O que abre e fecha diz como está em palavras** (`SaysIfOpen`). O Flutter tem uma marca para isso (`expanded`), mas ela só chega ao leitor no Android 16 em diante, e no iPhone nunca. A fileira aberta e a fechada soavam iguais.

**Um botão que dá lugar a outro continua o mesmo para o leitor.** "Avise quando for a minha vez" vira "Desligar", em outro canto da tela. Sem uma `GlobalKey` em comum o botão tocado some, o leitor perde o lugar e volta ao topo da página.

**Nem tudo que lê a tela é leitor de tela** (`ScreenReaderService`). No Android, o Flutter liga o `accessibleNavigation` para qualquer serviço que olhe a tela, e um gerenciador de senhas olha: o mapa virava lista na frente de quem enxerga. Quem sabe a verdade é o Android, que diz se a tela está sendo explorada com o toque, como faz quem usa o TalkBack. O `app.dart` corrige o `MediaQuery` com essa resposta, e o resto do app pergunta a ele como sempre. No iPhone, o Flutter já acerta.

**O TalkBack de verdade se ouve no emulador**, se a imagem dele tem a Play Store. Nas opções de desenvolvedor do TalkBack, "Display speech output" escreve na tela o que ele fala, e "Log output level" em VERBOSE leva cada fala para o `adb logcat` (marque depois de ligar o leitor uma vez, porque a primeira partida desfaz a escolha). O toque do `adb shell input` passa por fora do leitor; o do `adb emu event mouse` passa por ele, como um dedo. Assim apareceu o que nenhum teste mostrava: ao sair da conta, o título da tela nova cortava o aviso logo na primeira sílaba. Agora o aviso passageiro chega ao leitor um segundo depois.

**Os testes de imagem comparam blocos, não letras.** A letra sai diferente em cada computador, então as imagens do Git (`goldens/ci/`) trocam o texto por blocos. As legíveis saem junto com elas no `flutter test --update-goldens`, numa pasta com o nome do sistema (`goldens/windows/`). São só para olhar: o Git ignora e nenhum teste compara. A única diferença perdoada é o arredondamento, que o Windows e o Linux fazem cada um do seu jeito. Onde uma borda cai entre dois pixels, a cor sai até 3 de 255 diferente. E o Flutter arredonda a largura do texto para cima, então uma letra um fio mais larga leva a borda um pixel para o lado. Quem perdoa os dois é o `RoundingComparator`, e nunca para cima nem para baixo: um traço 0,1 pixel mais fino já não passa por ele. A altura da linha não precisa de perdão. O Windows a lê numa tabela da Roboto, e o Linux e os celulares, em outra, então os testes gravam a mesma altura nas duas antes de usar a letra (`withOneHeight`).

**Nome do teste conta o comportamento**, em inglês: `keeps the same key until an answer arrives`.

**Cobertura** é piso, não meta: 80% em `data/`, `domain/` e nos view models, sem contar arquivo gerado nem construtor `const`: quem chama esse é o compilador, e o relatório ora o dá como testado, ora não, conforme a ordem dos testes. Quem cobra é o `tool/check_coverage.dart`, no CI. O relatório do Flutter se cala sobre o arquivo que nenhum teste abre, então o script procura esses e acusa pelo nome.

## 7. Ferramentas e CI

| Ferramenta | Para quê |
|---|---|
| `fvm` | A mesma versão do Flutter no PC e no CI |
| `very_good_analysis` | Regras do analisador, mais rígidas que as do Flutter. Aviso quebra o CI |
| `dart format` | Formatação, a padrão do Dart |
| `build_runner` | Gera o código do `freezed`, do `json_serializable` e do `drift`. **O gerado não vai para o Git**, como o `target/` do Maven |
| Dependabot (`pub`) | Dependências, toda semana |

O `.github/workflows/mobile.yml` tem três jobs:

| Job | Máquina | O que faz | O que guarda |
|---|---|---|---|
| Conferir (`check`) | Ubuntu | Gera, formata, analisa e roda todos os testes sem aparelho | Cobertura e diferenças de imagem |
| Android | Ubuntu, com emulador | Compila a demonstração, a mesma que vai para o celular, roda as jornadas e fotografa as telas no Android 7, o mais antigo que o app aceita, e no 16 | APK e fotos |
| iPhone | macOS, com processador Intel | Compila para o simulador, roda as mesmas jornadas, fotografa | Fotos |

Roda quando `mobile/` muda. O `ci.yml` do backend ignora o app e os documentos dele.

O Mac é um Intel porque faltam no GitHub os com processador Apple: o job esperava 15 minutos por um e era cancelado, sem rodar nada ([relato de outros projetos](https://github.com/actions/runner-images/issues/15291)). O Xcode e o iPhone simulado são os mesmos nos dois, e para voltar basta trocar o nome da máquina no `mobile.yml`. Vai ser preciso: o Flutter avisa que uma versão futura não compila mais em Mac com Intel.

**Quem fotografa** é o `scripts/photograph-mobile.mjs`, que também roda no PC, com um emulador ligado. No Android ele acha cada coisa pelo nome, como o TalkBack, e toca nela. No simulador ninguém toca de fora, então o app abre de novo em cada endereço, e a versão de desenvolvimento conta o que um leitor de tela diria. A conta de quem já entrou e os assentos em lista não têm endereço próprio, então só saem no Android. A compra e a portaria também não: no iPhone, as fotos delas vêm das jornadas (§6). A foto só sai com o texto certo na tela, e a tela parada.

**Letra rasgada em tiras numa foto do iPhone** é defeito do Mac do CI, e não do app. O mesmo app saiu inteiro numa rodada e rasgado na outra. Nesta, até a tela inicial do iPhone, que é do sistema, veio com as tiras, e o app já estava fechado. Nenhum teste falha por isso. Para ver as telas inteiras, rode só o iPhone de novo.

O CI fica vermelho se uma tela não abre, sai em branco ou igual a outra, e se o app fecha sozinho ou reclama no log. O que estava na tela quando o script desistiu fica em `erro.png`. O que é do emulador, e não do app, ele contorna: um aviso do sistema por cima, a tela travada, um comando sem resposta. Nada espera para sempre.

## 8. Pronto quer dizer

- [ ] `flutter analyze` sem aviso e `flutter test` verde, com o teste de arquitetura
- [ ] Cada estado da tela no [02-screens.md](02-screens.md) tem um teste
- [ ] Os prints dos dois sistemas foram **olhados**, não só gerados
- [ ] A tela funciona com o TalkBack e com a letra em 200%
- [ ] Nada pessoal no log
- [ ] Decisão que mudou está no documento, e a tarefa marcada no [05-todo.md](05-todo.md)

Git é o do projeto: conventional commits em inglês na `develop`, um commit por passo, push a cada marco.

## 9. Skills

São as do time do Flutter ([flutter/agent-plugins](https://github.com/flutter/agent-plugins)), para quem usa agente no projeto. Onde uma skill e este documento discordarem, vale o documento.

| Skill | Quando |
|---|---|
| `flutter-apply-architecture-best-practices` | Funcionalidade nova: modelo, serviço, repositório, use case se precisar, ViewModel, View |
| `flutter-setup-declarative-routing` | Rotas (marco A0) |
| `flutter-add-widget-test`, `flutter-add-integration-test` | Testes de tela e jornadas |
| `flutter-build-responsive-layout`, `flutter-fix-layout-issues` | Telas largas e letra em 200% |
| `dart-use-primary-constructors` | A sintaxe nova do Dart |

O visual foi feito com a [impeccable](https://github.com/pbakaus/impeccable), que lê o `DESIGN.md`. Ela volta no marco A8, para auditar as telas prontas.
