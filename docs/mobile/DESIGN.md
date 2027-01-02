---
name: Esgotado no celular
description: O cartaz do show e o ingresso dele, na mão
colors:
  paper: "#f3f2ed"
  card: "#ffffff"
  sand: "#ebeae4"
  rule-soft: "#d3d1c8"
  ink: "#151515"
  ink-soft: "#55534c"
  field-line: "#6d6b64"
  vermilion: "#d4311a"
  vermilion-deep: "#b02512"
  vermilion-tint: "#fbe4df"
  vermilion-dashes: "#f6c9c0"
  green: "#1b7340"
  green-tint: "#e6f3ea"
  amber: "#9a5a00"
  amber-tint: "#fbf0dc"
  red: "#b3261e"
  red-tint: "#fbe9e7"
  blue: "#1f4fbf"
  blue-tint: "#e8eefb"
  seat-held: "#e2a400"
  seat-sold: "#cfcdc5"
typography:
  poster:
    fontFamily: "Archivo"
    fontSize: "58px"
    fontWeight: 900
    lineHeight: 0.86
    fontVariation: "'wdth' 62"
  poster-date:
    fontFamily: "Archivo"
    fontSize: "25px"
    fontWeight: 800
    lineHeight: 1
    fontVariation: "'wdth' 74"
  screen-title:
    fontFamily: "Archivo"
    fontSize: "38px"
    fontWeight: 850
    lineHeight: 1
    fontVariation: "'wdth' 68"
  section:
    fontFamily: "Archivo"
    fontSize: "21px"
    fontWeight: 800
    lineHeight: 1.05
    fontVariation: "'wdth' 72"
  clock:
    fontFamily: "Archivo"
    fontSize: "26px"
    fontWeight: 850
    lineHeight: 1
    fontVariation: "'wdth' 78"
    fontFeature: "'tnum'"
  badge:
    fontFamily: "Archivo"
    fontSize: "12.5px"
    fontWeight: 800
    lineHeight: 1.35
    letterSpacing: "0.04em"
    fontVariation: "'wdth' 80"
  stub-day:
    fontFamily: "Archivo"
    fontSize: "44px"
    fontWeight: 900
    lineHeight: 1
    fontVariation: "'wdth' 62"
  stub-month:
    fontFamily: "Archivo"
    fontSize: "17px"
    fontWeight: 800
    lineHeight: 1
    letterSpacing: "0.06em"
    fontVariation: "'wdth' 75"
  stub-time:
    fontFamily: "Archivo"
    fontSize: "14px"
    fontWeight: 700
    lineHeight: 1
    fontVariation: "'wdth' 85"
  stub-title:
    fontFamily: "Archivo"
    fontSize: "30px"
    fontWeight: 800
    lineHeight: 1.06
    fontVariation: "'wdth' 72"
  body-ios:
    fontFamily: "system-ui"
    fontSize: "17px"
    fontWeight: 400
    lineHeight: 1.35
    letterSpacing: "-0.43px"
  body-android:
    fontFamily: "system-ui"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.4
  support-ios:
    fontFamily: "system-ui"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.35
    letterSpacing: "-0.23px"
  support-android:
    fontFamily: "system-ui"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.4
  answer-ios:
    fontFamily: "system-ui"
    fontSize: "22px"
    fontWeight: 600
    lineHeight: 1.3
    letterSpacing: "-0.26px"
  answer-android:
    fontFamily: "system-ui"
    fontSize: "22px"
    fontWeight: 600
    lineHeight: 1.3
  tab-ios:
    fontFamily: "system-ui"
    fontSize: "11px"
    fontWeight: 500
    lineHeight: 1.35
    letterSpacing: "0.06px"
  tab-android:
    fontFamily: "system-ui"
    fontSize: "12px"
    fontWeight: 500
    lineHeight: 1.4
rounded:
  sm: "2px"
  md: "3px"
  seat: "8px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  xxl: "32px"
components:
  button-primary:
    backgroundColor: "{colors.vermilion}"
    textColor: "{colors.card}"
    rounded: "{rounded.md}"
    padding: "0 18px"
    height: "52px"
  button-primary-pressed:
    backgroundColor: "{colors.vermilion-deep}"
  button-secondary:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    padding: "0 18px"
    height: "52px"
  button-disabled:
    backgroundColor: "{colors.sand}"
    textColor: "{colors.ink-soft}"
  badge:
    rounded: "{rounded.sm}"
    padding: "1px 6px"
  chip:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    padding: "0 13px"
    height: "36px"
  chip-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.card}"
  field:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    padding: "0 12px"
    height: "48px"
  event-ticket:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    padding: "15px 14px"
  event-ticket-stub:
    backgroundColor: "{colors.vermilion}"
    textColor: "{colors.card}"
    width: "82px"
  deadline-strip:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.card}"
    height: "44px"
  pending-bar:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.card}"
    height: "60px"
  seat-free:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.seat}"
    size: "36px"
  seat-chosen:
    backgroundColor: "{colors.vermilion}"
    textColor: "{colors.card}"
  seat-mine:
    backgroundColor: "{colors.blue}"
    textColor: "{colors.card}"
  seat-held:
    backgroundColor: "{colors.seat-held}"
    textColor: "{colors.ink}"
  seat-sold:
    backgroundColor: "{colors.seat-sold}"
    textColor: "{colors.ink-soft}"
  gate-valid:
    backgroundColor: "{colors.green}"
    textColor: "{colors.card}"
  gate-refused:
    backgroundColor: "{colors.red}"
    textColor: "{colors.card}"
  gate-unsure:
    backgroundColor: "{colors.amber}"
    textColor: "{colors.card}"
---

# Design System: Esgotado no celular

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** aprovada
> **Base:** [00-idea.md](00-idea.md), [01-requirements.md](01-requirements.md) e o site ([styles.scss](../../frontend/src/styles.scss)) · **Próximo:** [02-screens.md](02-screens.md)
>
> A tabela acima são os valores que valem; o texto diz onde e por que usar. Os títulos estão em inglês porque o formato [DESIGN.md](https://github.com/google-labs-code/design.md) pede. 1 px aqui é 1 pt no iPhone e 1 dp no Android.

## Overview

**Creative North Star: "A parede de cartazes, agora na mão"**

O Esgotado é a parede de cartazes de show: título enorme, papel claro, preto e uma tinta vermelha. No celular a pessoa não olha a parede, ela segura o papel. Então cada etapa é um papel: o evento é um ingresso com canhoto, a fila é uma senha, a compra aprovada é um canhoto destacado, e a entrada é o ingresso aberto na tela.

A identidade é a do site e não muda. Mudam a escala, que passa a ser a do dedo, e quem manda na navegação: abas, botão de voltar, gestos e texto corrido são os de cada sistema. A marca mora no título, no papel, na tinta e no picote.

A cena de uso decide o resto. A pessoa está em pé, com uma mão, às vezes no sol e às vezes no escuro da porta do show, e quase sempre com um relógio correndo. Por isso a ação fica embaixo, o tempo fica sempre no mesmo lugar e nada depende só da cor.

**Key Characteristics:**

- Papel claro, preto e uma tinta só: o vermelhão.
- Título de cartaz que ocupa a largura do papel.
- Picote e meia-lua em tudo o que é ingresso.
- Faixa preta para o tempo que corre.
- Plano: sem sombra, sem vidro fosco, sem degradê.
- Só o tema claro, de propósito.

## Colors

Tinta sobre papel. O preto escreve, o vermelhão chama, e as cores de estado só aparecem quando há um estado.

### Primary

- **Vermelhão** (`vermilion`, #d4311a): o cartaz, o canhoto, a ação principal e o assento escolhido.
- **Vermelhão escuro** (`vermilion-deep`, #b02512): o vermelho que se lê em texto pequeno (links, aba selecionada) e o botão apertado.
- **Vermelhão lavado** (`vermilion-tint`, #fbe4df): o fundo da aba selecionada no Android.

### Neutral

- **Papel** (`paper`, #f3f2ed): o fundo de toda tela.
- **Cartão** (`card`, #ffffff): ingressos, campos, botões secundários e a área de baixo com a ação.
- **Areia** (`sand`, #ebeae4): botão desligado e o lugar do que ainda está carregando.
- **Tinta** (`ink`, #151515): texto, fios, faixa do tempo, barra de pendência e o que está selecionado.
- **Tinta suave** (`ink-soft`, #55534c): texto de apoio.
- **Fio suave** (`rule-soft`, #d3d1c8): separa linhas de uma lista. Nunca contorna um controle.
- **Linha do campo** (`field-line`, #6d6b64): contorno de campo e picote sobre branco.

### Estados

Cada um tem a cor cheia, para texto e contorno, e a lavada, para o fundo: **verde** (deu certo, ao vivo, livre), **âmbar** (atenção, com fila, sem internet), **vermelho** (deu errado, recusado) e **azul** (informação, assento já reservado por você).

### Contraste

| Par | Contraste | Serve para |
|---|---|---|
| Tinta no papel | 16,29:1 | Tudo |
| Tinta suave no papel | 6,87:1 | Texto de apoio |
| Vermelhão escuro no papel | 6,01:1 | Link e texto pequeno |
| Branco no vermelhão | 4,94:1 | Botão e canhoto |
| **Vermelhão no papel** | **4,40:1** | Só letra grande. Em texto pequeno, use o escuro |
| Branco no verde da portaria | 5,88:1 | VÁLIDO |
| Branco no vermelho da portaria | 6,54:1 | JÁ USADO e INVÁLIDO |
| Branco no âmbar da portaria | 5,47:1 | SEM RESPOSTA e CONFIRA |
| Verde no papel | 5,24:1 | Ao vivo |
| Âmbar no papel | 4,88:1 | Com fila |
| Tinta suave no assento vendido | 4,84:1 | O × |
| Tinta no assento reservado | 8,30:1 | O ponto |

O amarelo do assento reservado e o cinza do vendido somem no papel (1,96:1 e 1,42:1). Por isso o reservado leva contorno âmbar, e os dois levam marca.

### Named Rules

**The One Ink Rule.** Vermelhão é papel de cartaz ou é a ação principal, e cada tela tem uma ação principal só. Se a tela tem dois botões vermelhos, um deles está errado.

**The Double Mark Rule.** Nenhum estado se diz só com cor: vai uma marca ou uma palavra junto. Teste: a tela em preto e branco ainda conta a mesma história.

## Typography

**Display Font:** Archivo, variável em peso e largura, dentro do app (licença OFL)
**Body Font:** a do sistema: San Francisco no iPhone, Roboto ou a do fabricante no Android

A Archivo estreita e pesada é a voz do cartaz. Ela nunca escreve um parágrafo: texto corrido, campo, lista e botão usam a letra do aparelho, que a pessoa já lê o dia inteiro e já ajustou do tamanho dela.

### Hierarchy

- **Poster** (900, largura 62%, altura de linha 0,86, maiúsculas): título do evento, posição na fila, fileira e assento no ingresso, resposta da portaria. O tamanho é a largura do papel.
- **Poster date** (800, largura 74%, 25 px, maiúsculas): o dia e a hora no pé do cartaz, um em cada ponta.
- **Screen title** (850, largura 68%, 38 px, maiúsculas): o título das telas de aba e do pedido.
- **Section** (800, largura 72%, 21 px, maiúsculas): blocos dentro da tela.
- **Stub title** (800, largura 72%, 30 px, maiúsculas): quantos ingressos há no canhoto que destacou.
- **Clock** (850, largura 78%, 23 a 30 px, algarismos de largura fixa): tempo que corre e total a pagar.
- **Badge** (800, largura 80%, 12,5 px, espaço de 0,04 em, maiúsculas): COM FILA, MEIA, VÁLIDO.
- **Body** (400, 17 px no iPhone e 16 px no Android): tudo o que se lê. O que manda na linha vai em 600.
- **Answer** (600, 22 px): o que fazer com quem está na portaria, embaixo da palavra grande. Lê-se com o braço esticado.
- **Support** (400, 15 px no iPhone e 14 px no Android): o detalhe embaixo do que manda. O menor texto do app é o das abas, com 11 e 12 px.
- **Código** (400, 14 px, letras de largura fixa: Menlo no iPhone, a do sistema no Android): só o Pix copia e cola, que é para copiar e não para ler.

### Named Rules

**The Poster Rule.** O título do evento ocupa a largura do papel e nunca termina em reticências.

- **Na lista**, todas as linhas têm o mesmo tamanho, no menor número delas em que a letra fica com 44 px ou mais. O teto é 58 px.
- **Na tela do evento**, cada linha tem o seu tamanho e vai de um lado ao outro. São até 3, quantas couberem sem o cartaz ficar mais alto que largo nem passar de meia tela. O teto é 260 px.
- **A quebra** é a que deixa maior a menor das letras. Assim o "A" de "A Moça do Farol" não fica sozinho em cima, gigante.
- **O acento e a cedilha** ganham um espaço de 12% da letra, para não encostar na linha vizinha.
- **Título que nem em 3 linhas chega a 28 px** fica com 28 px e quantas linhas precisar.

**The Reader's Size Rule.** O texto obedece ao tamanho escolhido no sistema, até 200%, e a tela rola em vez de cortar. A letra do cartaz já está na largura máxima e não cresce; os outros usos da Archivo crescem até 130%.

## Layout

Uma coluna, com margem de 16 px, ou 24 px a partir de 600 dp. Listas e formulários não passam de 640 px de largura; só os ingressos da lista de eventos vão lado a lado, quantos couberem ([telas, §11](02-screens.md#11-telas-largas)).

A tela tem três andares, sempre na mesma ordem:

1. **Em cima**, a barra do sistema e, quando algo vence, a faixa preta com o tempo.
2. **No meio**, o que rola.
3. **Embaixo**, numa área branca com fio preto, o resumo do que foi escolhido e a ação principal. Com a tela deitada, é da altura que se tem pouco, e a área vira uma coluna à direita, de cima a baixo.

A escala de espaço é 4, 8, 12, 16, 24 e 32. Itens da mesma lista ficam a 12; blocos diferentes, a 24. O alvo de toque é de 44 px no iPhone e 48 px no Android, mesmo quando o desenho é menor, como nos filtros de 36 px.

O conteúdo vai de borda a borda e respeita a área segura dos dois sistemas: nada que se toca fica embaixo do recorte da câmera, da barra de gestos ou do teclado. Os ícones e botões do sistema, que ficam por cima, são escuros sobre o papel e claros sobre uma cor.

### Named Rules

**The Thumb Rule.** A ação que faz a tela andar fica embaixo, ao alcance do dedão; com a tela deitada, no pé da coluna da direita. Em cima só ficam voltar, fechar e compartilhar.

**The Black Strip Rule.** Tempo que corre tem lugar fixo: a faixa preta embaixo do título, dentro do fluxo, e a barra de pendência, nas abas. Nunca há dois relógios na mesma tela.

## Elevation & Depth

Não há sombra. O papel é plano, e quem separa os planos é o fio preto de 1,5 px: no contorno do ingresso, em cima das abas e em cima da área de ação, ou do lado dela. As listas usam o fio suave de 1 px.

Uma folha que sobe da base (filtros, confirmação) tem fundo branco, fio preto em cima e escurece o que está atrás com 40% de preto. As barras são opacas nos dois sistemas: o vidro fosco do iPhone deixaria o cartaz vazar por trás do texto.

## Shapes

Canto quase reto, de papel cortado: 3 px em ingresso, botão, campo e folha, 2 px em etiqueta. O assento é a exceção, com 8 px, porque precisa parecer uma cadeira e não um botão.

- **Picote:** traço de 2 px, sempre a 18 px da borda, com uma meia-lua de cada lado: raio de 10 px no ingresso da lista e de 12 px nos maiores. Sobre o branco ele é `field-line`; sobre o vermelhão, um rosa claro (`vermilion-dashes`).
- **Direção:** na lista, o canhoto destaca para o lado. Na tela inteira, para baixo.
- **Pílula** só existe onde o sistema desenha uma: o fundo da aba no Android e a chave de ligar e desligar.

### Named Rules

**The Perforation Rule.** Picote e meia-lua querem dizer "isto é um ingresso". Aviso, formulário e lista de pedidos não têm picote.

## Components

### Buttons

Um retângulo de papel com fio, de 52 px, com a largura da coluna.

- **Primary:** vermelhão com texto branco, um por tela.
- **Secondary:** branco, com fio preto de 1,5 px.
- **Apertado:** o fundo escurece (`vermilion-deep` ou `sand`) em 120 ms. Não encolhe nem pula.
- **Trabalhando:** o texto troca pelo que está acontecendo ("Reservando…"), com um giro pequeno ao lado, e o botão não aceita outro toque.
- **Desligado:** `sand` com `ink-soft`, e uma linha embaixo dizendo o que falta.
- **Foco de teclado:** contorno preto de 2 px a 2 px do botão.

### Chips

Filtros, com 36 px de desenho e 48 px de toque. O selecionado inverte: fundo preto e texto branco. A fila rola de lado e o último aparece cortado, para mostrar que há mais. O que abre uma folha, como o da cidade, tem ícone nas duas pontas.

### Lists

Linhas de papel separadas pelo fio suave, a largura toda para o toque: nome, detalhe embaixo em letra de apoio, valor na ponta e, se leva a algum lugar, uma seta. Com detalhe, o nome e o valor vão em negrito. Sem ele, como na versão do app, o nome é texto comum e o valor fica em `ink-soft`. Numa escolha, a de agora tem um ✓ desenhado. Com a letra em 150% ou mais, o valor desce para baixo do nome.

### Sheets

Folha branca com fio preto em cima. O título e o X ficam parados, e o que há embaixo rola. Fecha com o X, com um toque fora ou arrastando para baixo. A que tem busca já abre alta, para não pular de tamanho a cada letra.

### Questions

Só antes do que não tem volta, como soltar os assentos. É a janela de cada sistema, no meio da tela. O título é a pergunta, a frase conta o que acontece, e cada botão diz o que faz ("Ficar com eles", "Soltar") em vez de sim e não. O que não tem volta fica em `vermilion-deep` nos dois sistemas, porque o vermelho que o iPhone usa para isso tem 3,08:1 sobre o branco. O outro fica em preto. Fechar a janela é o mesmo que ficar.

### Event ticket (assinatura)

O item da lista de eventos. Corpo branco com o título do cartaz, a data, o local e o preço, e canhoto vermelhão de 82 px com dia, mês e hora. O cartão inteiro é um botão só, e com o dedo em cima o papel escurece (`sand` no corpo, `vermilion-deep` no canhoto). Com o evento aberto ao lado da lista, o ingresso dele fica assim, e o leitor de tela diz que é o selecionado. Etiqueta vem depois do conteúdo, nunca em cima do título. Enquanto a lista não chega, o lugar dela são ingressos em `sand`, com o picote. Lado a lado, os da mesma linha ficam todos da altura do maior, como no site.

Esgotado: o canhoto vira `ink`, com a palavra. Está desenhado, mas ainda não aparece: a lista de eventos do servidor não diz quando os lugares acabaram ([03 §15](03-architecture.md#15-o-que-o-backend-precisa)).

### Event poster (assinatura)

O alto da tela do evento é o cartaz: vermelhão da barra do sistema até o picote, com o título, o dia e a hora em branco. A própria tela é a metade de baixo do ingresso, e as meias-luas do picote mostram o papel dela. Puxado para baixo no iPhone, o cartaz continua para cima.

### Paid ticket (assinatura)

A compra aprovada. Em cima, um cartaz vermelhão com "✓ Pagamento aprovado", o título, o dia e a hora. Embaixo, o canhoto branco já destacado, 9 px abaixo e 2,2° torto, com quantos ingressos são, a fileira e os assentos. São 402 e 172 px de altura quando há espaço. Num celular menor cada um fica do tamanho das palavras, para o canhoto aparecer inteiro na hora em que cai. É a única tela em que a ação de baixo não tem a área branca: não há resumo para separar.

### Wallet ticket (assinatura)

O próximo evento é um cartaz vermelhão que destaca para baixo, com o botão "Abrir" no canhoto. Os seguintes usam o ingresso da lista.

### Queue slip (assinatura)

A senha da fila: papel branco, posição do tamanho da largura e, no canhoto, a hora estimada da vez.

### Seats

Quadrados de 36 px a cada 44 no iPhone, e de 40 px a cada 48 no Android, com o número dentro.

| Estado | Como é |
|---|---|
| Livre | Branco, fio verde de 2 px, número |
| Sua escolha | Vermelhão com ✓ desenhado |
| Reservado por você | Azul com ✓ desenhado |
| Reservado | Amarelo, fio âmbar, ponto preto |
| Vendido | Cinza com × desenhado |

As marcas são desenhadas pelo app, não são letras. Com o mapa afastado o número some primeiro, depois a marca, e fica a cor, que no livre é a do fio: um quadrado verde. Fora do tamanho do dedo o toque aproxima, não escolhe.

- **Palco:** uma faixa `sand` de pé arredondado, com a palavra em `ink-soft`. Fica parada em cima do mapa, porque diz para que lado ele está.
- **Letras das fileiras:** uma coluna de papel na borda esquerda, em `ink-soft` e negrito. Também é por ali que o iPhone volta de tela, sem o mapa andar junto. Com as fileiras apertadas, aparecem de duas em duas, de cinco em cinco, e assim por diante. Num setor mais estreito que a tela, vão para o lado do primeiro assento, porque na borda ficariam longe demais do que nomeiam.
- **Miniatura:** o setor inteiro em até 120 por 88 px, só cores, com um quadro preto no pedaço que está na tela. O espaço é o mesmo em todo setor, e nele nenhum assento passa de um quarto do tamanho que tem no mapa. Com a tela deitada, ela e a legenda ficam no alto da coluna, com a largura toda e até 120 px de altura.
- **Legenda:** o quadrado de 16 px com a marca, e a palavra. Com uma reserva aberta, "Guardado para você" entra no lugar de "Sua escolha". Com a letra grande ela desce para baixo do botão, que é o que não pode sair da tela.
- **Na lista,** cada número é um quadrado do tamanho do dedo com o mesmo fio e as mesmas cores, e o escolhido leva o ✓ ao lado do número.
- **Sem nada escolhido,** o que falta já está escrito logo acima do botão desligado, e a linha de baixo não repete.

### Inputs / Fields

Fundo branco, contorno `field-line` de 1,5 px, 48 px. O nome fica em cima e não some quando a pessoa digita. Com foco, o contorno vira preto com 2 px. Com erro, vira `red`, e a mensagem embaixo diz como resolver.

O de busca é a exceção: no lugar do nome, uma lupa e um exemplo do que escrever. O leitor de tela ouve o nome do mesmo jeito. Com algo escrito, um X apaga tudo.

### Two-way choice

Inteira ou Meia, Pix ou Cartão: dois retângulos colados, o escolhido em preto. Usado só com duas opções; de três em diante é lista.

### Deadline strip

Faixa preta de 44 px, de um lado ao outro da página, até o fio da coluna quando há uma: à esquerda o que está correndo, à direita o relógio, os dois na margem da página. Fica parada embaixo da barra enquanto o resto rola. No último minuto o relógio fica sobre vermelhão, até a borda. Quando zera, a faixa dá lugar ao que fazer agora.

### QR do Pix

Preto no branco, com uma borda branca de 4 quadrados em volta, porque sem ela a câmera não acha o código. Cada quadrado ocupa pixels inteiros. Fica recolhido em "Pagar com outro aparelho": no próprio celular, o que serve é copiar. Num tablet já vem aberto, porque o app do banco costuma estar no celular.

### Pending bar

Faixa preta de 60 px colada em cima das abas: quadrado vermelhão com o ícone, o que está pendente, e o tempo ou a posição na fila. É uma só, com o que vence primeiro. Tocar volta para lá.

### Navigation

A tela que continua de outra tem uma barra com voltar, o nome e pouco mais. O que se toca nela é `vermilion-deep` no iPhone, `ink` no Android e branco em cima do cartaz. Quando não há para onde voltar, a seta vira um X: no pedido aprovado, porque o que veio antes acabou, e no evento aberto ao lado da lista, porque ela continua ali.

Abas embaixo com ícone e nome. No iPhone, barra de abas com ícone e nome em `vermilion-deep` quando selecionada. No Android, barra de navegação do Material com o fundo `vermilion-tint` atrás do ícone. A partir de 600 dp, trilho do lado nos dois.

### Alerts

Retângulo com o contorno da cor do estado, fundo lavado, ícone, o que aconteceu e o que fazer. Dois botões ficam lado a lado ou, se as palavras não couberem, um em cima do outro. Aviso curto que não pede nada usa a barra passageira do Android e, no iPhone, a mesma faixa entrando por cima das abas: preta, com texto branco. O leitor de tela lê esse aviso um segundo depois de ele aparecer, porque a tela que veio junto fala antes o título dela.

### Gate answer (assinatura)

A metade de baixo da tela em verde, vermelho ou âmbar, com a marca e a palavra em letra de cartaz: dá para ler com o braço esticado. O âmbar é para quando o aparelho não tem certeza (SEM RESPOSTA e CONFIRA), e a frase diz o que fazer.

A outra metade é a câmera, e as duas não mudam de tamanho: a resposta sobe em 200 ms sobre o preto que já estava ali. Ela não desce. Quando vem outro ingresso, some de uma vez, para ninguém entrar com a resposta de quem veio antes.

Aqui a barra de cima é preta, com o que se toca em branco, inclusive o contorno do foco. A lanterna é um quadrado de 44 px com fio branco; ligada, ela inverte: fundo branco e desenho preto.

### Icons

De traço, 24 px, os de cada sistema: `CupertinoIcons` no iPhone e os do Material no Android. Um arquivo só no código decide qual usar. O de compartilhar e o de voltar são os que a pessoa conhece do aparelho dela.

## Do's and Don'ts

### Do:

- **Do** usar os valores do topo do arquivo. Cor, tamanho e espaço escritos soltos numa tela são erro.
- **Do** escrever o título do evento inteiro, em quantas linhas precisar.
- **Do** dizer o tempo que falta com um relógio e com a hora ("até as 10:35").
- **Do** manter a mesma ordem nos dois sistemas: só mudam a barra, o voltar, os ícones e a letra.
- **Do** deixar a tela pronta para 200% de texto antes de dizer que ela está pronta.

### Don't:

- **Don't** usar vermelhão (#d4311a) em texto pequeno sobre o papel: são 4,40:1.
- **Don't** pôr etiqueta ou frase pequena em cima de título.
- **Don't** usar sombra, vidro fosco, degradê ou cartão dentro de cartão.
- **Don't** usar emoji ou caractere especial no lugar de ícone.
- **Don't** usar o picote no que não é ingresso.
- **Don't** criar tema escuro nem chave de tema.
- **Don't** comemorar mais de uma vez: a festa é do canhoto que destaca quando o pagamento é aprovado.
