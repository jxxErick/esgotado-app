# Esgotado no celular

O app do Esgotado para iPhone e Android, em Flutter. É mais um cliente da mesma API do site: o que é dele é o aviso da vez na fila, o ingresso sem internet e a câmera da portaria.

O que ele faz, como é por dentro e o que falta está em [docs/mobile](../docs/mobile/00-idea.md).

## Rodar

O Flutter é o 3.50.4, fixado em `.fvmrc`. Com o [`fvm`](https://fvm.app) instalado, uma vez só:

```powershell
fvm install
fvm flutter pub get
fvm dart run build_runner build
```

O último comando gera o código que lê o JSON da API. Ele não vai para o Git, então repita quando mudar um arquivo de `lib/data/models/`.

São dois apps do mesmo código, e cabem juntos no celular:

| | Esgotado | Esgotado Demo |
|---|---|---|
| Fala com | O servidor em `SITE_URL` | Ninguém: o servidor de mentira vai dentro |
| Rodar | `fvm flutter run` | `fvm flutter run --flavor demo -t lib/main_demo.dart` |
