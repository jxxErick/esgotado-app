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

A conta é a mesma do site. Na demonstração não há senha: "Entrar" entra como uma cliente de exemplo.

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

Para ver o app andando, com um emulador ligado, rode da raiz do repositório. O script instala a demonstração, passa pelas telas e deixa uma foto de cada uma em `photos/`:

```powershell
cd mobile
fvm flutter build apk --release --flavor demo -t lib/main_demo.dart
cd ..
node scripts/photograph-mobile.mjs android mobile/build/app/outputs/flutter-apk/app-demo-release.apk photos
```

O iPhone só compila num Mac. Quem não tem um olha as fotos que o CI guarda em cada execução do workflow `Mobile`, ao lado das do Android 7 e do 16 e do APK da demonstração.
