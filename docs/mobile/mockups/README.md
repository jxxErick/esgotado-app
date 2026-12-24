# Desenhos das telas

São desenhos em HTML, não o app: servem para decidir antes de escrever Dart. As imagens prontas estão em [../img](../img), e o que cada tela faz está em [02-screens.md](../02-screens.md).

| Arquivo | O que tem |
|---|---|
| `screens.html` | A página que junta tudo. O nome depois do `#` escolhe a prancha: `escolher`, `fila`, `pagar`, `ingressos`, `portaria` ou `sistemas` |
| `screens.css` | As cores e as peças, as mesmas do site ([styles.scss](../../../frontend/src/styles.scss)) |
| `screens.js` | O conteúdo de cada tela |
| `qr.js` | Um QR do tamanho do de verdade. Quem ler encontra um aviso de que é só um desenho |

Para abrir, instale o front uma vez, porque a letra Archivo vem de lá (`npm ci` em `frontend/`), e abra `docs/mobile/mockups/screens.html#escolher` no navegador.

As imagens saíram do Chrome sem janela, com 1371 × 1034 e escala 1,5. Os Androids estão em Roboto. Nos iPhones, a letra é a Inter, parecida com a San Francisco da Apple, que este PC não tem.
