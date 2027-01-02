# Esgotado no celular — Plano de tarefas

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** marcos A0 (24/12/2026), A1 (25/12/2026), A2 (26/12/2026), A3 (27/12/2026), A4 (29/12/2026), A5 (30/12/2026), A6 e A7 (01/01/2027) prontos; do A3 falta medir o mapa num celular de verdade
> **Base:** [01-requirements.md](01-requirements.md) · [02-screens.md](02-screens.md) · [03-architecture.md](03-architecture.md) · [04-code-standards.md](04-code-standards.md)
>
> Legenda: `[ ]` a fazer · `[~]` em andamento · `[x]` feito · **(RFMxx)** = requisito atendido
> Os marcos começam com A, de app, para não confundir com os do [sistema](../03-todo.md). Cada um termina com algo que se usa no Android e com o CI verde nos dois sistemas. Commits na `develop`, um por passo, com push a cada marco.

A ordem segue a compra. O mapa vem cedo (A3) porque é a parte com mais chance de dar errado.

---

## Marco A0 — Fundação
*Pronto quando:* o app abre no Android com as três abas vazias e a cara do Esgotado, o teste de arquitetura quebra com um arquivo no lugar errado, e o CI compila e fotografa os dois sistemas.

- [x] **TA0.1** Flutter 3.50.4 no PC, fixado com o `fvm`; projeto em `mobile/` com os dois apps (`br.dev.erick.soldout` e o `.demo`), ícone e abertura
- [x] **TA0.2** Pastas do [04 §1](04-code-standards.md#1-pastas) e o `architecture_test.dart` com as regras M1 a M11, testado com exemplos certos e errados **(RNFM02)**
- [x] **TA0.3** Tema com as cores, letras, espaços e tempos do [DESIGN.md](DESIGN.md); botão, campo, etiqueta e canhoto, com testes de imagem **(RNFM09)**
- [x] **TA0.4** `Result`, falhas, `Command`, `AppConfig` que recusa `http://` fora do `localhost` **(RNFM04 parte)**
- [x] **TA0.5** Cadeia de clientes HTTP: prazo, relógio do servidor, repetição, token, Problem Details
- [x] **TA0.6** Rotas com as abas, cada uma com a própria pilha
- [x] **TA0.7** `DemoHttpClient` com a primeira rota, o script que grava as respostas da API e o teste de contrato **(RFM27 parte)**
- [x] **TA0.8** `mobile.yml` com os três jobs, `ci.yml` ignorando `mobile/`, Dependabot com `pub` **(RNFM10)**

## Marco A1 — Eventos
*Pronto quando:* no celular ligado ao PC, busco um evento da stack local, abro o cartaz e vejo os setores com os lugares livres mudando.

- [x] **TA1.1** A rede e a demonstração ligadas ao app, com o log só no desenvolvimento; lista com busca, categorias, cidade, puxar e carregar mais; tocar na aba já aberta sobe a lista **(RFM01)**
- [x] **TA1.2** Banco cifrado com a chave no cofre e fora de qualquer cópia do celular, e a última lista guardada para quando não há internet **(RNFM03 parte)**
- [x] **TA1.3** O cartaz: título que ocupa a largura do papel, com teste para título curto, comprido e com letra em 200%
- [x] **TA1.4** Página do evento com a ação de baixo por situação e os lugares livres ao vivo: leitura do SSE, foto e stream juntos, reconexão e segundo plano **(RFM02, RNFM08 parte)**
- [x] **TA1.5** Compartilhar e ver no mapa **(RFM03)**

A leitura do SSE era do A3 e veio antes, porque a página do evento já conta os lugares ao vivo. Até o A6, "Entrar na fila" só avisava: "Por enquanto a fila é pelo site. No app, ela chega em breve."

## Marco A2 — Login
*Pronto quando:* entro pela página do Keycloak, fecho o app, volto no dia seguinte e continuo logado; saio, e o aparelho não guarda nada.

- [x] **TA2.1** Cliente `soldout-mobile` no realm, e o script para o realm que já existe ([03 §15](03-architecture.md#15-o-que-o-backend-precisa)) **(RFM24)**
- [x] **TA2.2** `KeycloakSessionRepository`: entrar, criar conta, uma renovação por vez, e queda de rede que não desloga **(RFM24)**
- [x] **TA2.3** Entrar no meio de uma ação e continuar de onde parou
- [x] **TA2.4** Tela da conta, e sair apagando o login **(RFM25 parte)**

Sair apaga o login e, desde o A4, a compra que ficou no meio. Os ingressos e os avisos entraram nessa limpeza nos marcos em que nasceram (A5 e A6). Até a carteira chegar, a aba Ingressos dizia que eles estavam no site.

Conferido no emulador com a stack local: entrar, criar conta, desistir, abrir de novo sem internet, sair, e o login encerrado pelo servidor. Ali apareceram dois jeitos de o Android perder o login na volta do navegador, que nenhum teste mostrava. A correção dos dois está no [03 §7](03-architecture.md#7-login). Ouvir a conta com o TalkBack mostrou mais dois defeitos, contados no [04 §6](04-code-standards.md#6-testes).

## Marco A3 — Assentos
*Pronto quando:* escolho dois assentos com o polegar num mapa de 5.000 lugares, vejo um deles ser tomado por outra pessoa, e a medida do RNFM06 está escrita, batendo ou não.

- [x] **TA3.1** A tela do mapa em cima dos lugares ao vivo do A1, um setor por vez; o assento escolhido que outra pessoa pegou sai da escolha com aviso **(RFM04, RNFM08)**
- [x] **TA3.2** Desenho do setor: fileiras fixas, miniatura, toque que aproxima e toque que escolhe **(RFM04)**
- [~] **TA3.3** Medir num Android de verdade com 5.000 lugares; se não passar, `drawRawAtlas` **(RNFM06)**. Falta o celular: a ferramenta está pronta (`tool/measure_map.dart`) e o mapa já usa `drawRawAtlas`, porque no emulador só passou assim ([mobile/README.md](../../mobile/README.md#medir-o-mapa))
- [x] **TA3.4** Escolha por lista, que abre primeiro com o leitor de tela **(RFM05)**
- [x] **TA3.5** Reservar com `Idempotency-Key`, assento perdido, limite, reserva já aberta, soltar **(RFM06)**

Neste marco o pagamento ainda era pelo site; ele veio para o app no A4. Em evento com fila o mapa abria só para olhar, até o A6.

Conferido no emulador com a stack local e um evento de 5.000 lugares: escolher dois assentos, perder um para outra pessoa, criar a conta no meio e voltar com a reserva feita, passar do limite, a reserva aberta em outro aparelho, soltar, a conexão que cai, e pagar no site e voltar. Um intermediário engoliu a resposta de uma reserva que o servidor já tinha feito: o app repetiu com a mesma chave, e a reserva continuou uma só. Escolher, reservar e soltar foram feitos também só com os gestos do TalkBack, e o mapa e a lista vistos com a letra em 200%.

Só ali apareceram quatro defeitos, já corrigidos: o mapa visto de longe engasgava, a recusa do servidor saía com o tipo do problema na frente ("Conflito."), o TalkBack não contava que os assentos tinham sido soltos, e repetia "Ao vivo" e "Guardado para você" cada vez que uma pergunta fechava. O quinto apareceu na foto do CI no Android 7: o mapa virava lista quando outro serviço, como um gerenciador de senhas, olhava a tela.

## Marco A4 — Pagamento
*Pronto quando:* compro de ponta a ponta no celular, com Pix e com cartão, e mato o app no meio sem perder nada.

- [x] **TA4.1** Pagamento com inteira, meia, cupom e o tempo da reserva; a página do evento passa a levar à reserva aberta **(RFM10)**
- [x] **TA4.2** Pedido ao vivo com todos os estados, e o Pix com copia e cola primeiro **(RFM11, RFM12)**
- [x] **TA4.3** O canhoto que destaca, com a versão de "reduzir movimento"
- [x] **TA4.4** Barra de pendência gravada no banco, e apagada ao sair da conta **(RFM13, RFM25 parte)**
- [x] **TA4.5** Meus pedidos **(RFM14)**
- [x] **TA4.6** Jornada 3: o app morreu no meio da compra. No Android o processo morre de verdade; no iPhone, o app monta tudo outra vez só com o que gravou
- [x] **TA4.7** Abrir o login no iPhone simulado e voltar para o app, com uma página de mentira no lugar do Keycloak ([03 §17](03-architecture.md#17-riscos-e-limites)) **(RFM24)**. Foi sem o `patrol`, pelo motivo que está no [04 §6](04-code-standards.md#6-testes)

Em evento com fila ainda não se comprava pelo app: a vez veio no A6.

Conferido no emulador com a stack local: pagar com Pix, pela página do banco simulado, e com cartão; meia num dos assentos e o cupom, até o ingresso; um cupom errado; e o app morto no pagamento e de novo com o Pix na tela, que volta com tudo o que já estava escolhido. A demonstração passa pela mesma compra a cada push, no Android 7, no 16 e no iPhone.

Ali apareceram três defeitos que os testes não mostravam, já corrigidos: quem desistia de um cupom recusado não conseguia fechar o pedido, o mapa oferecia soltar uma reserva que já era pedido, e com um ingresso só as frases falavam no plural.

Do pagamento ao canhoto, a compra foi feita também só com os gestos do TalkBack, na demonstração. Ouvir mostrou mais três: o código do Pix chegava calado, quem reabria o app não ficava sabendo da compra que tinha ficado no meio, e o canhoto dizia "2 inteira, 3 meia" dos assentos 2 e 3, como se fosse a quantidade. Lá também uma reserva e um Pix venceram com o app morto, e a barra contou isso quando ele abriu.

## Marco A5 — Ingressos
*Pronto quando:* ponho o celular em modo avião e o ingresso abre, com o QR lido pela portaria do site.

- [x] **TA5.1** Carteira que lê sempre do banco, por evento, com a hora da última atualização; sair apaga os ingressos, e pergunta antes **(RFM15, RFM16, RFM25 parte)**
- [x] **TA5.2** Ingresso aberto: QR desenhado pelo app, brilho, tela acesa, passar de um para o outro **(RFM17)**
- [x] **TA5.3** Conferir o QR da tela com a portaria do site, nos dois sentidos: o novo é VÁLIDO, o usado é JÁ USADO
- [x] **TA5.4** Jornada 2: sem internet **(RNFM03)**. Na demonstração, um botão da aba Conta corta a internet, e serve também a quem só quer ver

Conferido no emulador com a stack local, num show da mesma noite: dois ingressos comprados no app e pagos com Pix, um deles meia. A portaria do site leu a tela e respondeu VÁLIDO; na segunda vez, JÁ USADO, e a carteira passou a dizer "1 de 2 já entrou". O outro foi lido com o celular em modo avião, sem alcançar o servidor, e com o app morto e aberto de novo: VÁLIDO, com o aviso para conferir a meia. Ainda sem internet, sair perguntou e apagou os dois, que voltaram ao entrar de novo. Com os dois já usados, não perguntou.

A câmera da portaria era de mentira: a imagem da tela, torta e um pouco desfocada, no lugar do vídeo. Medido com ela, o QR é lido quando ocupa pouco mais de um quarto da largura da imagem, menos do que o quadrado que a portaria desenha para enquadrar. Falta com uma câmera de verdade.

Num celular baixo, como o iPhone SE, as letras do assento tomavam o lugar do QR, que ficava com dois terços da largura do papel, ou menos. Agora são elas que diminuem.

Carteira, ingresso aberto, a pergunta antes de sair e o pedido pago foram ouvidos no TalkBack. O botão que corta a internet também, e ele ficava calado ao ligar de novo: corrigido, por enquanto só com teste.

## Marco A6 — Fila e avisos
*Pronto quando:* entro na fila, apago a tela, o celular avisa na hora e o toque abre o mapa com o passe.

- [x] **TA6.1** Sala de espera, no ritmo que o servidor manda **(RFM07)**
- [x] **TA6.2** Passe, e o evento com fila de ponta a ponta **(RFM09)**
- [x] **TA6.3** Aviso da vez: as duas permissões do Android, a do iPhone, e o que a tela diz quando a pessoa recusa **(RFM08)**
- [x] **TA6.4** Lembrete do evento e as chaves de cada aviso; sair cancela os agendados **(RFM18, RFM26, RFM25 parte)**
- [x] **TA6.5** Jornada 1: a compra inteira. No Android ela é feita também por fora do app, porque de dentro não dá para apagar a tela nem tocar num aviso

Conferido no emulador com o Android 15 e a stack local, num evento que deixa entrar uma pessoa por minuto. O lugar andou no ritmo do servidor. Com o app morto e a tela apagada, o servidor deu a vez às 17:08:19 e o celular avisou às 17:08:22. O toque no aviso abriu os assentos com o passe contando, e a compra foi até o ingresso, com Pix e com o lembrete já marcado.

O resto foi visto na demonstração, no mesmo emulador: o aviso que sobrevive a reiniciar o celular; o lembrete, com o relógio do aparelho adiantado até o dia do evento, que abre o QR; dizer não a cada permissão e mudar de ideia nos ajustes; e sair da conta, que não deixa nenhum alarme.

Ouvir a fila no TalkBack mostrou três defeitos que os testes não mostravam, já corrigidos. Quem tocava em "Desligar" era levado de volta ao topo da página. "Aviso ligado" era dito duas vezes. E, na volta da pergunta das permissões ou dos ajustes do Android, ninguém dizia no que tinha dado. Neste, a primeira correção passou nos testes e continuou muda no aparelho, e por isso eles agora ouvem como o Android ([04 §6](04-code-standards.md#6-testes)).

O CI achou mais um, no iPhone simulado: o pacote dos avisos corta a fração de segundo, e o celular avisava até um segundo antes da hora marcada. A folga de 3 segundos depois da vez cobria isso, e agora a hora vai arredondada para cima. E mostrou uma coisa boa: no Android 7 do emulador o processador dorme junto com a tela, e nas oito vezes em que isso aconteceu o aviso chegou assim mesmo. Quem não voltava a responder era o emulador, e por isso o roteiro das fotos agora o segura acordado.

Falta um celular de verdade: há fabricantes que matam o alarme de quem fechou o app, e no emulador isso não acontece. Do iPhone, o que falta está no [03 §17](03-architecture.md#17-riscos-e-limites).

## Marco A7 — Portaria
*Pronto quando:* com a conta da portaria, leio um ingresso do app em outro celular: verde na primeira, vermelho na segunda.

- [x] **TA7.1** Evento e nome do portão, lembrados pelo aparelho **(RFM20)**
- [x] **TA7.2** Câmera, lanterna, uma leitura por vez e as cinco respostas, com vibração **(RFM21)**
- [x] **TA7.3** Leitura sem resposta e o CONFIRA, com teste para dois aparelhos com o mesmo nome de portão
- [x] **TA7.4** Jornada 4: a portaria

Conferido no emulador com o Android 15, a stack local e a câmera do app, que leu na parede de uma sala de mentira o QR de ingressos comprados na hora ([04 §6](04-code-standards.md#6-testes)). A meia deu VÁLIDO e pediu o documento. O mesmo ingresso de novo deu JÁ USADO, com a hora e o portão. O de outro evento e um QR qualquer deram INVÁLIDO, cada um com o seu motivo. Com a resposta do servidor perdida no caminho, a tela disse SEM RESPOSTA depois de 8 segundos e, na segunda leitura, CONFIRA.

Também se viu ali: negar a câmera, liberar nos ajustes e voltar com ela já ligada; ler com o celular deitado; a câmera desligar quando o app sai da frente; o evento e o portão lembrados depois de sair da conta e de fechar o app; e a conta perder o papel no meio do trabalho, que fecha a leitura e diz por quê. No TalkBack, cada resposta é dita sozinha, na ordem em que aparece.

O emulador mostrou dois defeitos que os testes não mostravam, já corrigidos. O Android tomava a vibração curta do VÁLIDO por toque de tecla, e ela sumia em quem desligou a do teclado; agora ela toca até com o celular no silencioso. E dois botões lado a lado ficavam de alturas diferentes quando o nome de um deles pedia duas linhas.

Uma foto do CI levou a mais um, que vinha do A5. Com os três botões do sistema no pé da tela, o Android 15 em diante os mantinha escuros sobre as cores, por mais que o app os pedisse claros. Ele só obedece à janela que diz também a cor da barra, e o Flutter deixou de dizer. Agora o app diz, e nas fotos do Android 16 os botões saem brancos. O roteiro das fotos também pergunta ao sistema no que deu, porque há emulador em que quem os desenha é a tela inicial, sem consultar o app.

Falta a cena da frase lá em cima com dois celulares de verdade: um cartaz não tem o brilho nem o reflexo de uma tela, e a câmera do emulador não tem lanterna. Do iPhone, o que falta está no [03 §17](03-architecture.md#17-riscos-e-limites).

## Marco A8 — Acabamento
*Pronto quando:* quem abre o repositório vê as telas dos dois sistemas, os números medidos e baixa a demonstração.

- [x] **TA8.1** Demonstração completa: fila acelerada, assento tomado, banco de mentira e portaria **(RFM27)**
- [ ] **TA8.2** Auditoria com a `impeccable`, TalkBack em todas as telas, letra em 200% e revisão dos textos. Já se sabe de um defeito: ao abrir um evento, o leitor diz "Voltar", e não o nome do evento **(RNFM05, RNFM11)**
- [ ] **TA8.3** Telas largas em duas colunas: 600 e 840 dp **(RNFM01)**
- [x] **TA8.4** Medir a partida e o mapa em modo final, e escrever os números **(RNFM06, RNFM07)**. Estão no [mobile/README.md](../../mobile/README.md#medir-o-mapa) e são do emulador; os de um celular esperam por um, como os do TA3.3
- [ ] **TA8.5** README com prints de iPhone e Android, vídeo curto e como rodar
- [ ] **TA8.6** APK da demonstração numa release do GitHub

## Backlog (C)

- Escolher dois assentos juntos com um toque
- Push do servidor quando o lote entra **(RFM28)**
- O link do evento e o do e-mail abrindo no app **(RFM29)**
- Um id por leitura na portaria, no lugar do CONFIRA ([03 §15](03-architecture.md#15-o-que-o-backend-precisa))
- Leitor externo na portaria **(RFM22)** e portaria sem internet **(RFM23)**
- Ingresso na Carteira da Apple e na do Google **(RFM19)**
- iPhone de verdade pelo TestFlight, com a conta da Apple
- Lojas, com o que elas pedem ([03 §16](03-architecture.md#16-se-um-dia-for-para-as-lojas)) e a exclusão da conta **(RFM30)**
