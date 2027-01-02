# Esgotado no celular

[![Mobile](https://github.com/jxxErick/esgotado-app/actions/workflows/mobile.yml/badge.svg?branch=develop)](https://github.com/jxxErick/esgotado-app/actions/workflows/mobile.yml)

O app do Esgotado para iPhone e Android, em Flutter. É mais um cliente da mesma API do site: o que é dele é o aviso da vez na fila, o ingresso sem internet e a câmera da portaria.

O que ele faz, como é por dentro e o que falta está em [docs/mobile](../docs/mobile/00-idea.md).

## Rodar

O Flutter é o 3.50.4, fixado em `.fvmrc`. Com o [`fvm`](https://fvm.app) instalado, uma vez só:

```powershell
fvm install
fvm flutter pub get
fvm dart run build_runner build
```

O último comando gera o código que lê o JSON da API, o do banco e o dos estados das telas. Ele não vai para o Git, então repita quando mudar um modelo, uma tabela ou um estado.

São dois apps do mesmo código, e cabem juntos no celular:

| | Esgotado | Esgotado Demo |
|---|---|---|
| Fala com | O servidor em `SITE_URL` | Ninguém: o servidor de mentira vai dentro |
| Rodar | `fvm flutter run` | `fvm flutter run --flavor demo -t lib/main_demo.dart` |

Sem `SITE_URL`, o servidor é `http://localhost:8040`, a stack deste PC. O `localhost` do celular é ele mesmo, então ligue-o no cabo, com a depuração USB ativada, e mande essa porta para o PC. Num emulador é igual:

```powershell
adb reverse tcp:8040 tcp:8040
fvm flutter run
```

Para entrar na conta, o Keycloak precisa conhecer o app. Uma stack nova já nasce conhecendo. Numa que já existia, rode uma vez, da raiz do repositório e com ela no ar:

```powershell
node scripts/add-mobile-client.mjs
```

A conta é a mesma do site. Na demonstração não há senha: "Entrar" entra como uma cliente de exemplo, que já tem dois ingressos.

Para ver o app sem internet, toque em "Cortar a internet" na aba Conta da demonstração, feche e abra de novo. Com o app de verdade, é pôr o celular em modo avião.

Para ver um evento esgotar na sua frente, toque em "Chamar uma multidão", na aba Conta da demonstração, e abra os assentos de qualquer evento. Em cerca de um minuto não sobra nenhum, e quem demora perde o lugar que escolheu.

Para pagar um Pix, toque em "Abrir o app do banco (simulado)" no pedido: na demonstração o banco é uma página dentro do app, e o pedido se confirma quando você volta.

Para ver a fila e o aviso da vez, entre na fila da Noite do Rock, na demonstração, e toque em "Avise quando for a minha vez". Depois, "Acelerar a fila", na aba Conta, faz a vez chegar em 30 segundos: é o tempo de fechar o app e apagar a tela.

Para ver a portaria, toque em "Trabalhar na portaria", na aba Conta da demonstração, e escolha o Riso Solto, para o qual a cliente já tem ingressos. No lugar da câmera há ingressos de exemplo: cada toque põe um na frente dela, e "Inteira" é o da cliente. Depois de "Voltar a comprar", ele aparece usado na carteira. Com o app de verdade, a aba Portaria é de quem tem o papel `gate`; na stack deste PC, a conta `portaria`.

Outro servidor vai na compilação e precisa ser HTTPS: `fvm flutter run --dart-define=SITE_URL=https://…`.

## Conferir

O que o CI confere em todo push que mexe no app:

```powershell
fvm dart format .
fvm flutter analyze
fvm flutter test --coverage
fvm dart run tool/check_coverage.dart
```

Quando uma peça muda de cara de propósito, `fvm flutter test --update-goldens` desenha de novo as imagens que os testes comparam.

Para ver o app andando, com um emulador ligado, rode da raiz do repositório. O script instala a demonstração, passa pelas telas, compra um ingresso e deixa uma foto de cada uma em `photos/`. No meio da compra ele mata o app duas vezes, e ela tem de continuar de onde estava. Depois entra numa fila, liga o aviso, fecha o app e apaga a tela: o celular tem de avisar, e o toque no aviso tem de abrir os assentos. Com os ingressos comprados, vai trabalhar na portaria e lê o mesmo duas vezes: só a primeira deixa entrar. No fim, corta a internet e mata o app mais uma vez, e os ingressos têm de abrir:

```powershell
cd mobile
fvm flutter build apk --release --flavor demo -t lib/main_demo.dart
cd ..
node scripts/photograph-mobile.mjs android mobile/build/app/outputs/flutter-apk/app-demo-release.apk photos
```

As duas compras, os ingressos sem internet e a portaria também rodam de dentro do app, que é como o CI os confere no iPhone:

```powershell
cd mobile
fvm flutter test integration_test --flavor demo
```

O iPhone só compila num Mac. Quem não tem um olha as fotos que o CI guarda em cada execução do workflow `Mobile`, ao lado das do Android 7 e do 16 e do APK da demonstração.

## Medir o mapa

A meta do mapa de 5.000 lugares (RNFM06) se mede num Android de verdade, ligado no cabo:

```powershell
cd mobile
fvm flutter run --profile --flavor demo -t tool/measure_map.dart
```

O app abre no maior setor da demonstração e mexe no mapa sozinho por meio minuto: arrasta, lança, aproxima e afasta, com gente comprando em volta. O resultado sai no terminal, nas linhas que começam com `RNFM06`. Montar e pintar um quadro são trabalhos de duas threads, ao mesmo tempo, então ele está no prazo quando nenhum dos dois passa de 16 ms.

Em 02/01/2027, com o app em modo final, foram oito rodadas no emulador do Android 15 deste PC:

| | Voltas da tela com um quadro novo | Quadros no prazo, na melhor e na pior rodada |
|---|---|---|
| Arrastar e lançar, com o assento do tamanho do dedo | 100% nas oito | 100% e 72% |
| O mesmo, com o mapa afastado | 100% nas oito | 100% e 86% |
| Aproximar e afastar | 100% em sete e 99,8% em uma | 100% e 96% |

O mapa não engasgou em nenhuma, mas a conta do prazo só passou dos 95% nos três movimentos em duas das oito. Pintar um quadro leva 2 ms, e 95% deles saem em até 5 ms. Quando um se atrasa, porém, os seguintes ficam prontos cedo e esperam a tela, e o Flutter soma essa espera ao tempo de pintar.

**A meta ainda não foi medida num celular.** No emulador quem pinta é a placa de vídeo do PC, então o número só serve para comparar duas versões, uma logo depois da outra.

## Medir a partida

A meta é de até 2 segundos do toque no ícone aos eventos na tela (RNFM07). Com a stack deste PC no ar e o celular no cabo, da raiz do repositório:

```powershell
cd mobile
fvm flutter build apk --release --flavor soldout -t tool/measure_start.dart
cd ..
node scripts/measure-mobile-start.mjs mobile/build/app/outputs/flutter-apk/app-soldout-release.apk
```

O script instala o app, **apaga o que ele guardava** e o abre 20 vezes, sempre do zero: 10 como no primeiro dia e 10 com a lista da última vez guardada. O relógio começa quando o Android ouve que tem de abrir o app e para quando o quadro com os eventos fica pronto.

| | Primeiro quadro, metade em até | Eventos na tela, metade em até | A pior das 10 |
|---|---|---|---|
| Como no primeiro dia | 0,72 s | 0,90 s | 1,31 s |
| Com a lista da última vez | 0,52 s | 0,69 s | 0,80 s |

São também de 02/01/2027 e do emulador. A folga é grande, mas o processador é o do PC, e falta o número de um celular.
