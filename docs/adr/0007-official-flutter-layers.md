# ADR 0007 — As camadas oficiais do Flutter, conferidas pelo build

**Status:** proposta, junto com as specs do app · **Data:** 24/12/2026

## Contexto

O backend tem uma pasta por camada, com todas as classes daquele tipo, e o build quebra se alguém sair disso ([ADR 0002](0002-layers-at-service-root.md)). O app precisa da mesma clareza. Só que tela não é controller: ela tem estado, vida própria e duas ou três classes que só fazem sentido juntas.

O time do Flutter publica uma arquitetura recomendada e uma skill que a ensina para agentes ([flutter-apply-architecture-best-practices](https://github.com/flutter/agent-plugins)). As duas dizem o mesmo: dados e domínio separados **por tipo**, tela separada **por funcionalidade**.

## Decisão

Seguir essa estrutura, com os nomes dela:

```
lib/
├── data/       services/ · repositories/ · models/       todas as classes de cada tipo
├── domain/     models/ · use_cases/                      Dart puro
└── ui/
    ├── core/                                             tema e peças usadas em várias telas
    └── features/<funcionalidade>/views/ · view_models/
```

- **MVVM.** Cada tela tem uma View e um ViewModel. O ViewModel é um `ChangeNotifier` com um estado imutável só.
- **`provider`** entrega as dependências, e nada mais. Estado não passa por ele.
- **Use case só quando a regra junta dois ou mais repositórios.** Se não junta, o ViewModel fala direto com o repositório.
- **Interface em todo repositório.** Os testes usam um falso no lugar, e o aviso agendado no aparelho pode virar push sem mexer em quem o chama.
- Um teste, o `architecture_test.dart`, lê os `import` de cada arquivo e quebra quando alguém cruza uma camada, põe classe na pasta errada ou foge do nome. É o ArchUnit do app.

## Alternativas descartadas

| Alternativa | Por que não |
|---|---|
| "Clean Architecture" com três camadas dentro de cada funcionalidade | Repete `data/`, `domain/` e `presentation/` em cada pasta, e o ingresso, que serve a quatro telas, não tem dono. É a pasta por assunto que o backend já evitou |
| Tudo por tipo, inclusive as telas | Uma pasta com 14 telas e outra com 14 view models, longe uma da outra. O que muda junto ficaria separado |
| Bloc | Bom, e bem mais código por tela: evento, estado e bloc. O app não tem um fluxo que peça isso |
| Riverpod | Junta estado e injeção na mesma ferramenta e se espalha pelo código todo. Mais difícil de trocar e de explicar |

## Consequências

- **Bom:** quem conhece Flutter reconhece a pasta sem ler documento, e o time do Flutter mantém a explicação.
- **Bom:** a regra não depende de lembrar. Pasta, nome e dependência errados quebram o teste, no PC e no CI.
- **Custo:** duas classes de modelo para a mesma coisa, a da API (`HoldApiModel`) e a do app (`Hold`). Compensa: quando a API muda, só o repositório sente.
- **Custo:** o `ChangeNotifier` avisa a tela inteira. Onde isso pesar, como no mapa e no relógio, a View escuta só a parte que muda.
