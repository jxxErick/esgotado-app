# ADR 0006 — App de celular em Flutter, neste repositório

**Status:** proposta, junto com as specs do app · **Data:** 24/12/2026

## Contexto

O Esgotado precisa de um app para iPhone e Android ([ideia](../mobile/00-idea.md)). Quem faz é uma pessoa, num PC com Windows e sem Mac. O app precisa de coisas que o site não alcança: aviso com o app fechado, cofre do sistema, banco local, câmera nativa. E ele fala com uma API que ainda muda.

## Decisão

- **Flutter**, um código só para os dois sistemas. O que é de cada aparelho (navegação, gestos, permissões) muda na tela, não na regra.
- Na pasta **`mobile/`** deste repositório, ao lado do `frontend/`, com projeto, testes e fluxo de CI próprios.
- O iPhone é compilado e testado num **Mac do GitHub Actions**, de graça para repositório público.

## Alternativas descartadas

| Alternativa | Por que não |
|---|---|
| Kotlin e Swift, um app para cada | Tudo em dobro, e a parte em Swift sem Mac para rodar |
| Kotlin Multiplatform com Compose | Reaproveitaria o Kotlin do Giro, mas no iPhone tem menos pacote pronto para login, câmera e aviso |
| React Native | Serviria. O Flutter ganha no mapa: desenhar 5.000 lugares direto na tela já vem com ele, igual nos dois sistemas; no React Native entraria mais uma biblioteca |
| O site instalado na tela inicial (PWA) | Com ele fechado, só avisa se um servidor de push mandar. O aviso da vez, que é o principal motivo do app, ficaria de fora |
| Um repositório só para o app | A API mudaria aqui e o app quebraria lá. Junto, o mesmo commit muda os dois lados |

## Consequências

- **Bom:** um código, uma suíte de testes e um lugar só para ler a história da API e de quem a usa.
- **Bom:** o CI do backend não roda quando só o `mobile/` muda, e vice-versa.
- **Custo:** mais uma linguagem no repositório (Dart) e mais um CI, com um job num Mac.
- **Limite:** problema que só aparece no iPhone é investigado pelo CI, por print e por log. Instalar num iPhone de verdade depende da conta paga da Apple ou de um Mac emprestado.
