# Esgotado no celular — Telas

> **Versão:** 0.1 · **Data:** 24/12/2026 · **Status:** aprovada
> **Base:** [01-requirements.md](01-requirements.md) e [DESIGN.md](DESIGN.md) · **Próximo:** [03-architecture.md](03-architecture.md)
>
> As imagens são desenhos em HTML ([mockups/](mockups/)), não o app. Elas mostram a compra de dois ingressos do começo ao fim, com os mesmos horários e valores em todas as telas.

---

## 1. Para quem e em que cena

| Cena | O que a tela faz |
|---|---|
| Fila aberta às 10:00, a pessoa está trabalhando | Mostra a hora da vez e deixa guardar o celular. O aviso traz de volta |
| Chegou a vez, 15 minutos no relógio, todo mundo disputando | Assentos do tamanho do dedo, ação embaixo, tempo sempre no mesmo lugar |
| Vai ao app do banco e volta | O pedido continua onde estava e se atualiza na hora |
| Porta do show, escuro, sem sinal, fila atrás | Com o app aberto, dois toques até o QR, sem internet e com a tela no brilho máximo |
| Portaria, uma pessoa a cada poucos segundos | A resposta se lê com o braço esticado e se sente na mão |

**Como saber que deu certo:** do aviso ao Pix copiado, com dois ingressos, são **6 toques** (aviso, dois assentos, reservar, fechar pedido, copiar). Do ícone do app ao QR aberto são **3** (app, aba Ingressos, Abrir).

**O que o app não tem:** carrossel de boas-vindas, propaganda, recomendação, tela de login própria e tema escuro.

## 2. Caminhos

```
ABAS     Eventos ───────────── Ingressos ─────── Portaria ─────────── Conta
            │                      │                (só papel gate)      │
         T1 lista               T9 por evento    T13 evento e portão  T11 conta
            │  └ T2 cidade         │                │                    │
         T3 evento              T10 ingresso     T14 leitura          T12 meus pedidos
            ├────────────┐         aberto                                │
         T6 fila      T4 mapa ⇄ T5 lista                              T8 pedido
            └─ na vez ──►│
                      T7 pagamento ──► T8 pedido ──► T9
```

- **Abas só nas telas de cima** (T1, T9, T11, T12 e T13). Do evento até o pedido a tela é inteira: ali o que importa é terminar.
- **Voltar nunca perde nada.** Sair da fila, do mapa ou do pagamento não solta o lugar, a escolha nem a reserva; o que está correndo vai para a barra de pendência (§3). Por isso não existe "tem certeza que quer sair?".
- **Depois de fechar o pedido, voltar não cai no pagamento**, que já não vale. Vai para Eventos.
- **Cada aba guarda onde a pessoa estava.** Tocar na aba já aberta volta ao topo dela. No Android, voltar numa aba que não é Eventos leva para Eventos, e só dali sai do app.
- **Os endereços são os do site** onde o site tem a mesma tela (`/eventos/:id`, `/eventos/:id/fila`, `/checkout/:holdId`, `/pedidos/:id`, `/ingressos`), para o link do e-mail abrir no app um dia (RFM29).

## 3. A barra de pendência

Fica colada em cima das abas enquanto algo corre (RFM13). É uma só, com o que vence primeiro. O lugar na fila, que não vence, vem por último.

| Pendência | Texto | À direita | Toque |
|---|---|---|---|
| Pix por pagar | Pague o Pix · R$ 267,30 · Noite do Rock | Tempo do Pix | T8 |
| Cartão que o banco ainda não respondeu | Esperando o banco · R$ 267,30 · Noite do Rock | Tempo do pedido | T8 |
| Reserva sem pedido | 2 assentos guardados · Noite do Rock | Tempo da reserva | T7 |
| Passe na mão | Chegou a sua vez · Noite do Rock | Tempo do passe | T4 |
| Lugar na fila | Noite do Rock, na fila · Sua vez por volta das 10:20 | Posição | T6 |

O nome do evento vai no fim da segunda linha, porque é o que pode ser cortado, e a frase não depende dele: "Pague o Pix da" não serviria para "Forró do Sertão".

Com mais de uma, o canto mostra "+1", e o toque abre uma folha com todas. Lá cada uma diz até que horas vale, porque uma tela não tem dois relógios. Quando a pendência acaba, a barra diz o que houve por 4 segundos ("O tempo da reserva acabou", "Pagamento aprovado") e some; o toque ainda leva até ela. Com o prazo do Pix no fim e sem a resposta do servidor, a barra troca o relógio por "Conferindo o pagamento…": ninguém é convidado a pagar fora do prazo.

Ela é gravada no aparelho. Se o sistema fechar o app, ela volta na próxima abertura, conferida com o servidor, e leva ao pagamento como ele estava: a inteira ou a meia de cada assento, o Pix ou o cartão, e o cupom. O que acaba enquanto outra tela cobre as abas não vira notícia nela: a outra tela já contou.

![Eventos com a barra de pendência no iPhone e no Android, e a tela da conta](img/sistemas.png)

## 4. Comprar

![Eventos, evento e mapa de assentos no iPhone](img/escolher.png)

**Vale para todas as telas:** a espera só aparece depois de 300 ms. Passados 5 segundos, a tela diz "Está demorando mais que o normal. Continue por aqui." e segue esperando, porque na abertura das vendas o servidor pode levar até 30 segundos para responder. Tentar de novo não faria andar mais rápido.

As frases daqui para baixo falam de dois assentos. Com um só, vão no singular: "O assento voltou à venda".

### T1 Eventos · `/eventos` · RFM01

**Para quê:** achar o show.

Nome do app, cidade, busca, categorias e os ingressos em lista, o mais próximo primeiro. A busca acontece enquanto a pessoa digita, 300 ms depois da última letra. O cabeçalho sai ao rolar para baixo e volta ao rolar para cima. Puxar atualiza; perto do fim carrega mais 12.

| Estado | O que aparece |
|---|---|
| Carregando | Três ingressos em `sand`, sem brilho passando, só depois de 300 ms. Antes disso, a lista que já estava |
| Nada encontrado | "Nenhum evento encontrado." e o botão "Limpar filtros" |
| Nada à venda | "Nenhum evento à venda por enquanto. Volte daqui a pouco!" |
| Carregando mais | Um giro pequeno no fim da lista, só depois de 300 ms |
| O resto não veio | "Não deu para carregar mais eventos." e "Tentar de novo", embaixo do que já veio |
| Sem internet | Aviso âmbar com "Ver ingressos" e "Tentar de novo", e embaixo a última lista com a hora dela: "Última lista, de hoje às 18:02" |
| Erro do servidor | O texto que o servidor mandou, e "Tentar de novo" |
| Tentando de novo | O aviso fica no lugar, e o botão diz "Tentando…" |

Sem internet, a busca e as categorias somem, porque não teriam onde procurar. Só ficam se já havia um filtro ligado, para a pessoa poder tirar: a lista guardada é a de todos os eventos.

### T2 Cidade · folha sobre a T1 · RFM01

Campo de texto, "Qualquer cidade", e embaixo as cidades dos próximos 50 eventos. Enquanto essa resposta não vem, as dos eventos que já estão na tela. A de agora tem um ✓.

A sugestão importa: o servidor compara o nome inteiro (sem ligar para acento ou maiúscula), então "Reci" não acha Recife. Aqui, sim: o que a pessoa digita aperta a lista, e a tecla de busca do teclado escolhe a única que sobrou. Cidade fora da lista também vale, na linha "Procurar em “Caruaru”". A última escolhida fica para a próxima vez.

### T3 Evento · `/eventos/:id` · RFM02, RFM03

**Para quê:** decidir e entrar.

Em cima, o cartaz, com voltar e compartilhar na barra. Ao rolar, ele sai e o nome do evento aparece ali. Embaixo do picote: local, "Ver no mapa" (abre o app de mapas), descrição e os setores com preço e lugares livres ao vivo. Tocar num setor abre o mapa nele. Se há fila e a pessoa ainda não tem o passe, o mapa abre só para olhar, com "Entrar na fila" embaixo. Compartilhar manda o nome, o dia, a hora, o lugar e o endereço da página no site.

| Estado | O que aparece |
|---|---|
| Carregando | O cartaz vazio e, depois de 300 ms, linhas em `sand` no lugar do resto |
| Contando os lugares | Os setores já com o preço e a altura certa, e em cima "Buscando os lugares livres…" |
| Conexão caiu | Os últimos números, e em cima "Reconectando…", em âmbar |
| Setor sem lugar | "Esgotado" no lugar do número |
| Sem internet | Aviso âmbar e "Tentar de novo" |
| O evento não existe | O texto que o servidor mandou, e "Ver eventos" |

A ação de baixo é uma só, e muda com a situação:

| Situação | Botão | Linha de apoio |
|---|---|---|
| Sem fila | Escolher assentos | Até 4 por pedido |
| Com fila | Entrar na fila | Você escolhe os assentos na sua vez. |
| Já está na fila | Ver meu lugar | Sua vez por volta das 10:20 |
| Tem o passe | Escolher assentos | Seu passe vale até as 10:35 |
| Tem reserva aberta | Continuar o pagamento | Guardados até as 10:34 |
| Tem Pix a pagar | Continuar o pagamento | O Pix vence às 10:34 |
| Nenhum lugar livre | Esgotado (desligado) | Se alguém desistir, o lugar volta a aparecer aqui. |
| Já começou | Vendas encerradas (desligado) | Este evento já começou. |

### T4 Assentos no mapa · `/eventos/:id/assentos` · RFM04, RFM06

**Para quê:** pegar os lugares antes dos outros.

De cima para baixo: a faixa com o tempo do passe (só em evento com fila), os setores, com o preço no que está aberto, o palco e as fileiras. Embaixo: legenda, o setor inteiro em miniatura com um quadro no pedaço que está na tela, a escolha com a soma, "Ver em lista" e "Reservar".

O mapa abre no tamanho do dedo, na fileira livre mais perto do palco. Quem volta com assentos já escolhidos cai neles. O palco e as letras das fileiras ficam parados na borda enquanto o mapa anda.

A escolha pode juntar setores, e aí diz de qual é cada um: "Camarote A1, Cadeira Inferior C7 e C8".

| Gesto | O que faz |
|---|---|
| Arrastar | Anda pelo setor |
| Dois dedos | Aproxima e afasta: de caber o setor inteiro até o dobro do tamanho do dedo |
| Toque com o mapa afastado | Aproxima ali. Não escolhe nada |
| Toque num livre | Escolhe, com vibração curta. Outro toque tira |
| Toque num vendido ou reservado | Diz por que não dá: "C2 já foi vendido." ou "C3 está reservado. Se a pessoa desistir, ele fica livre." |
| Toque na miniatura | Leva o mapa para lá, no tamanho do dedo |

| Estado | O que aparece |
|---|---|
| Carregando | O palco e a grade em `sand`, já no tamanho certo |
| Evento com fila, sem o passe | O mapa é só para olhar, com "Entrar na fila" embaixo. Tocar num livre diz "Você escolhe os assentos na sua vez." |
| Alguém pegou o seu | Sai da escolha, vibra, e o aviso: "C7 acabou de ser reservado por outra pessoa." |
| Passou do limite | "São até 4 assentos por pedido. Tire um para escolher outro." |
| Sem login | O botão diz "Entrando…", e na volta a reserva segue sozinha |
| Reservando | "Reservando…". Até a resposta chegar, nada sai da escolha: quem acabou de segurar o C7 pode ser esta própria reserva |
| Sem resposta | "O servidor não respondeu. Toque em Reservar de novo: se já deu certo, os assentos aparecem guardados." O segundo toque nunca faz outra reserva |
| Reservado | Os assentos ficam azuis. Embaixo, "Guardados para você até as 10:34", "Continuar o pagamento" e "Soltar os assentos", que pergunta antes, porque outra pessoa pode pegar. Só depois de soltar dá para escolher outros |
| Soltou | "C7 e C8 voltaram à venda." |
| Já fechou o pedido, e falta pagar | "Soltar" sai da tela: um pedido não se desfaz, só vence. Tocar num livre diz "Para escolher outros, pague antes o pedido aberto." |
| Já fechou o pedido no site | Soltar não dá mais, e o servidor diz por quê: "Essa reserva já virou um pedido." |
| O tempo da reserva acabou | "O tempo da reserva acabou e os assentos voltaram à venda." O mapa volta a aceitar escolha |
| Pagou no site | Na volta ao app: "Pagamento aprovado. Os assentos são seus." |
| Já tem reserva aberta | Folha com os assentos dela, "Continuar a reserva" e "Soltar e reservar estes". Se ela já virou um pedido, só dá para continuar |
| Conexão caiu | "Ao vivo" vira "Reconectando…", em âmbar. O mapa fica na tela, e "Reservar" espera. O leitor de tela só fala da conexão quando ela cai e quando volta |
| Passe venceu | A faixa vira "Seu passe venceu" e o botão, "Entrar na fila de novo" |
| Já começou | "Vendas encerradas", desligado |
| Sem internet, ou o evento não existe | O mesmo da T3 |

### T5 Assentos em lista · mesma rota, outro modo · RFM05

As fileiras do setor com quantos livres cada uma tem; tocar abre os números. A lista chega com uma aberta: a dos assentos já escolhidos ou, sem escolha, a primeira que tem lugar. A escolha é a mesma do mapa, e trocar de modo não perde nada. Com o leitor de tela ligado, é este que abre primeiro. Só o leitor conta: um gerenciador de senhas também olha a tela, e não troca o mapa pela lista. A pessoa que preferir a lista continua nela da próxima vez.

Só aparecem os números que dá para escolher. O que outra pessoa pega com a fileira aberta não some, porque os vizinhos pulariam para debaixo do dedo: fica no lugar, riscado, até a fileira fechar.

### T6 Fila virtual · `/eventos/:id/fila` · RFM07, RFM08, RFM09

![A sala de espera, o aviso na tela bloqueada e os assentos em lista, no Android](img/fila.png)

**Para quê:** saber a hora da vez e poder guardar o celular.

Uma senha de papel. Em cima do picote, a posição, quantos faltam e quanto já andou. No canhoto, a **hora** estimada, que é mais fácil de guardar que "16 minutos", e o botão do aviso.

O caminho do aviso, na primeira vez:

1. A pessoa toca em "Avise quando for a minha vez".
2. O sistema pede para mandar notificações (iPhone, e Android 13 em diante).
3. No Android 14 em diante falta mais uma permissão, "Alarmes e lembretes", que vem desligada. Uma folha explica antes de abrir os ajustes: "Sem ela, ele pode atrasar o aviso em 1 hora ou mais, e o seu passe vale 15 minutos." Quem toca em "Deixar assim" fica com o aviso, e a tela diz que ele pode atrasar.
4. O botão vira "Aviso ligado para as 10:20", com "Desligar" ao lado.

A escolha vale também para as próximas filas, e a mesma chave está na aba Conta (T11).

**O aviso** diz "Chegou a sua vez: Noite do Rock" e "Você tem até as 10:35 para escolher e reservar.", com o botão "Escolher assentos". Tocar nele ou no resto dá no mesmo: o app pergunta ao servidor, e o mapa só abre se ele disser que a vez chegou.

| Estado | O que aparece |
|---|---|
| Entrando | "Entrando na fila…" no lugar do número, e no canhoto "A hora da sua vez aparece aqui." |
| Falta pouco (até 2 min) | Sem oferta de aviso: "Falta pouco. Fique por aqui." O leitor de tela diz isso com o lugar, uma vez, e se cala até a vez chegar |
| Chegou a vez, tela aberta | Vibra, e o mapa abre sozinho com "Chegou a sua vez. Escolha seus assentos." |
| Chegou a vez, app fechado | O aviso, com até que horas o passe vale |
| Chegou a vez, em outra tela | A barra de pendência muda e vibra |
| A pessoa disse não à permissão | "Os avisos estão bloqueados neste aparelho. Volte às 10:20, ou deixe o app aberto nesta tela." e "Abrir os ajustes" |
| Só falta a permissão de alarmes | "Aviso ligado para as 10:20", e embaixo "O Android pode atrasar o aviso em 1 hora ou mais, e o seu passe vale 15 minutos." e "Deixar avisar na hora" |
| Sem internet | O último número, com a hora dele, e "Seu lugar continua guardado." |
| Passe vencido sem uso | "Seu passe venceu às 10:35. Quer entrar na fila de novo?", avisando que volta para o fim |
| Quem abre o endereço sem estar na fila | "Você não está na fila deste evento" e "Entrar na fila". A tela não pega um lugar sozinha |
| A fila fechou | O motivo que veio do servidor e "Voltar ao evento" |
| Sem login | "Entre para ver o seu lugar na fila." e "Entrar" |

A hora muda quando o servidor responde, e o aviso agendado muda junto.

### T7 Pagamento · `/checkout/:holdId` · RFM10

![Pagamento, Pix e pagamento aprovado no iPhone](img/pagar.png)

**Para quê:** conferir e fechar, sem digitar nada.

Tudo já vem escolhido: inteira em cada assento e Pix. Cada assento tem Inteira ou Meia. O cupom fica recolhido em "Tenho um cupom" e, aplicado, vira a faixa verde. O total e "Fechar pedido" ficam sempre à vista. No fim da lista, "Soltar os assentos", que pede confirmação porque outra pessoa pode pegar.

| Estado | O que aparece |
|---|---|
| Fechando | "Fechando…", e o botão não aceita outro toque. Se a resposta se perder, o app pergunta de novo e recebe o mesmo pedido |
| Fechou e não teve resposta | "O servidor não respondeu", em cima do botão, e as escolhas travadas. Tocar de novo traz o mesmo pedido, nunca outro |
| Cupom errado | A mensagem do servidor embaixo do campo, com o código ainda lá. "Fechar pedido" confere antes um código digitado e não aplicado; se ele já foi recusado, fecha sem ele, pelo total que está na tela |
| Falta 1 minuto | O relógio da faixa fica sobre vermelhão |
| Tempo acabou | "O tempo da reserva acabou. Os assentos voltaram à venda. Se ainda estiverem livres, dá para reservar de novo." e "Escolher assentos de novo" |
| Já foi paga, no site por exemplo | "Essa reserva já virou um pedido" e "Ver o pedido" |
| Soltou os assentos | Volta ao mapa: "Cadeira Inferior C7 e C8 voltaram à venda." |
| Cartão | "O cartão é simulado: o banco responde em instantes." |

### T8 Pedido · `/pedidos/:id` · RFM11, RFM12

**Para quê:** pagar e saber que deu certo.

Quem compra no celular paga no celular, então o copia e cola vem primeiro e o QR fica recolhido em "Pagar com outro aparelho". Num tablet ele já vem aberto: o app do banco costuma estar no celular. O app do banco é simulado: é uma página do site, que abre no navegador. A demonstração não tem site, e traz a dela, com as mesmas cores. Ao voltar, o app pergunta na hora se já foi pago; com a tela aberta, pergunta a cada 2 segundos, ou a cada 1 enquanto o código não vem. Fechado o pedido, voltar leva aos eventos: atrás dele não há mais nada para pagar.

| Estado | O que aparece |
|---|---|
| Gerando o Pix | "Gerando o Pix…" no lugar do código. Quando ele chega, o leitor de tela avisa: "Código Pix copia e cola, pronto para copiar" |
| Copiou | O botão vira "Copiado" por 2 segundos, com vibração curta |
| Sem internet | "Sem internet. Quando ela voltar, esta tela confirma sozinha.", com o código ainda lá para copiar |
| Prazo acabou, sem resposta ainda | "O prazo acabou. Conferindo se o pagamento chegou a tempo…", e o código sai da tela |
| Aprovado | O canhoto destaca (§9), e embaixo "Guardados neste aparelho: abrem sem internet." e "Ver ingressos". A frase só aparece quando os ingressos chegaram mesmo ao aparelho; se não vieram, fica "Eles também vão por e-mail para …". No canhoto cada assento leva a letra da fileira, "A2 inteira, A3 meia": no desenho era só o número, e "2 inteira, 3 meia" parecia a quantidade |
| Cartão em análise | "Esperando o banco responder sobre o cartão…" |
| Recusado | "O banco recusou o pagamento. Os assentos voltaram à venda." e "Tentar de novo" |
| Venceu | "O prazo para pagar acabou. Os assentos voltaram à venda." e "Escolher de novo" |
| Pagou depois do prazo | "O pagamento chegou depois do prazo. O dinheiro está voltando para você." e depois "Dinheiro devolvido." |

## 5. Ingressos

![Ingressos, ingresso aberto e eventos sem internet, no Android](img/ingressos.png)

### T9 Ingressos · `/ingressos` · RFM15, RFM16

O próximo evento é um cartaz; os outros, ingressos em lista; os que passaram ficam recolhidos. No dia, a data vira "Hoje, 21:00". A linha de cima diz a hora da última atualização, porque a tela abre do que está guardado e só depois pergunta ao servidor.

| Estado | O que aparece |
|---|---|
| Sem login | "Entre para ver seus ingressos." e "Entrar" |
| O login terminou sozinho | Os ingressos continuam ali, embaixo de "Seu login terminou. Os ingressos continuam aqui e valem na portaria. Para atualizar, entre de novo." e "Entrar" |
| Nenhum | "Você ainda não tem ingressos. Eles aparecem aqui assim que o pagamento é aprovado." e "Ver eventos" |
| Só de eventos que passaram | "Nenhum evento pela frente." e "Ver eventos", com os que passaram recolhidos embaixo |
| Sem internet | Tudo igual, com a hora da última atualização. Não é erro, então não há aviso. Só quem puxa a lista ouve "Sem internet. Os ingressos guardados continuam valendo." |
| Já usado | O canhoto vira `ink`: "Entrou às 20:14". Quando só parte entrou, "1 de 2 já entrou" |
| O celular nunca perguntou se pode avisar | Embaixo do próximo evento: "Quer um lembrete no dia?", "O app avisa 3 horas antes de cada evento, com o ingresso a um toque.", com "Quero" e "Não precisa" |

**O lembrete** diz "Daqui a pouco: Noite do Rock" e "Às 21:00, Arena Recife.", com o botão "Abrir ingresso", que leva direto ao QR. Ele já vem ligado para quem deixou o app avisar da fila. Aos outros a carteira oferece uma vez só: qualquer resposta encerra a pergunta, e a chave fica na Conta. Ela também não aparece quando faltam menos de 3 horas, porque aí não há mais o que lembrar.

Um evento só passa 12 horas depois de começar. O servidor não sabe a que horas ele termina, e ninguém pode perder o ingresso de vista no meio do show.

### T10 Ingresso aberto · `/ingressos/:eventId` · RFM17

Setor, fileira e assento em letra de cartaz, e o QR com a largura toda. A tela vai ao brilho máximo e não apaga; ao sair, tudo volta como estava. Abre no primeiro que ainda não foi usado. O gesto de lado, ou um toque em "1 de 2", passa para o próximo do mesmo evento. O × fecha, e o voltar do sistema também.

| Estado | O que aparece |
|---|---|
| Vale | "VÁLIDO", ao lado de "INTEIRA" ou "MEIA". Na meia, "Leve o documento da meia-entrada." |
| Já usado | "JÁ USADO", e o papel do QR vira `ink` com "Entrou às 20:14". O QR continua ali, porque a portaria pode precisar ler de novo |
| O evento passou | "JÁ PASSOU", e a tela não acende |
| Um estado que o app não conhece | Nenhuma etiqueta: "VÁLIDO" só aparece com certeza |
| Não está neste aparelho | "Neste aparelho não há ingressos para esse evento." e "Ver ingressos" |
| Celular baixo | As letras do assento diminuem para o QR continuar grande: é ele que a portaria lê |
| Celular deitado | O QR ao lado do assento, na altura toda. A tela não trava em pé: quem gira o celular tem um motivo |

## 6. Conta

### T11 Conta · `/conta` · RFM24, RFM25, RFM26

**Sem login:** "Entrar" e "Criar conta", que abrem a página do Keycloak no navegador do sistema, com uma linha que diz que a conta é a do site e que o app nunca vê a senha. **Com login:** o nome no título, o e-mail, pedidos e avisos. Nos dois casos, a versão do app e as licenças.

**Avisos** são duas chaves: "A sua vez na fila" ("Toca quando chega a hora de escolher os assentos") e "O dia do evento" ("Toca 3 horas antes de começar"). Uma chave só fica ligada quando o aviso vai mesmo sair. Ligar pede as mesmas permissões da fila (T6). Bloqueados nos ajustes do celular, elas aparecem desligadas, com "Os avisos estão bloqueados neste aparelho" e "Abrir os ajustes" embaixo. Sem a de alarmes, a da fila diz "Sem a permissão de alarmes, pode atrasar 1 hora ou mais".

**Sair** fica sozinho no pé da tela: "Sair deste aparelho" e, embaixo, o que isso apaga (o login, os ingressos guardados e os avisos marcados) e o que continua ("Em outros aparelhos, você continua na conta."). Do site a tela não fala, porque no navegador do mesmo celular ele pode sair junto ([03 §7](03-architecture.md#7-login)). A tela volta às duas portas e avisa "Você saiu da conta neste aparelho."

**Com um ingresso guardado que ainda vale, sair pergunta antes**, porque na porta do show pode não haver sinal para entrar de novo: "Sair deste aparelho?", "Os 2 ingressos guardados saem daqui também. Para abrir de novo, você vai precisar de internet e do seu login.", com "Sair" e "Ficar". Sem nenhum, ou só com usados e passados, não pergunta: entrar de novo resolve.

O app só pede login quando precisa: entrar na fila, reservar, ver ingressos ou pedidos. Enquanto a página está aberta, o botão diz "Entrando…". Depois de entrar, a pessoa volta para onde estava e o app termina o que ela pediu. Quem fecha a página volta para o mesmo lugar, sem aviso de erro.

### T12 Meus pedidos · `/pedidos` · RFM14

Lista simples, sem picote, do mais novo para o mais velho: evento, valor, dia em que o pedido foi feito ("Pedido de hoje", "Pedido de 20 de dezembro") e a etiqueta do estado (Aguardando pagamento, Confirmado, Recusado, Vencido, Estornando, Estornado). O toque abre o pedido (T8), e voltar cai na lista.

- **Chega-se por Conta**, na linha "Meus pedidos", que conta quantos esperam o Pix ("1 esperando o Pix"). As abas continuam embaixo.
- **Enquanto um deles pode mudar sozinho**, a lista pergunta de novo a cada 5 segundos. Puxar para baixo pergunta na hora.
- **Sem login:** "Entre para ver os seus pedidos.", com o botão ali mesmo. **Sem nenhum pedido:** diz isso e leva aos eventos.
- **Sem internet:** a lista que já estava na tela fica, com o aviso de que pode ter mudado.

## 7. Portaria

![Escolha do evento e as respostas VÁLIDO e JÁ USADO, no Android](img/portaria.png)

### T13 Evento e portão · `/portaria` · RFM20

Os eventos que podem ser conferidos agora e o nome deste portão. O aparelho lembra dos dois: da próxima vez a aba já mostra tudo preenchido, a um toque da câmera. Embaixo do campo: "Aparece para quem ler o mesmo ingresso em outro portão."

A lista pode ter 50 eventos, e o de hoje está entre os primeiros. Aparecem os 3 mais próximos, o escolhido, se não for um deles, e "Ver mais 12 eventos". "Começar a ler" fica parado embaixo e, desligado, diz o que falta: "Escolha o evento para começar." ou "Dê um nome ao portão para começar."

| Estado | O que aparece |
|---|---|
| Nada para conferir | "Nenhum evento para conferir agora." |
| O evento lembrado saiu da lista | "Escolha outro evento", "O que este aparelho conferia não está mais na lista.", com o nome do portão já preenchido |
| Sem internet | O aviso, com "Tentar de novo". Os eventos que já estavam na tela ficam |
| A conta perdeu o papel | A aba some, e a Conta abre com "Esta conta não trabalha mais na portaria." Vale também no meio de uma leitura |
| O login terminou sozinho | Igual, com "Seu login terminou. Entre de novo para continuar." |

### T14 Leitura · `/portaria/leitura` · RFM21

A câmera fica na metade de cima e a resposta na de baixo, desde o começo: o lugar de apontar não muda quando a resposta sobe. No alto, o evento e o portão e, se o aparelho tem uma, a lanterna à direita. A resposta fica até a próxima leitura. Antes da primeira, a metade de baixo diz "Aponte a câmera para o QR do ingresso."

| Resposta | Cor | Vibração | O que diz |
|---|---|---|---|
| **VÁLIDO** | Verde | Uma, curta | Setor, fileira e assento. Na meia, "confira o documento" |
| **JÁ USADO** | Vermelho | Duas | A hora e o portão da primeira entrada |
| **INVÁLIDO** | Vermelho | Duas | O motivo. Se é de outro evento, qual e quando |
| **SEM RESPOSTA** | Âmbar | Duas | "Não deixe entrar ainda. Leia de novo." E o motivo, se o servidor deu um |
| **CONFIRA** | Âmbar | Duas | "Este aparelho leu este ingresso às 20:14 e ficou sem resposta. Se é a mesma pessoa, pode entrar." |

A última existe porque a internet pode cair **depois** de o servidor marcar a entrada e **antes** de a resposta chegar. Na segunda leitura o servidor diz JÁ USADO, e está certo, mas quem está na porta nunca entrou. O app não decide sozinho: conta o que aconteceu, e a pessoa da portaria decide.

**Entre uma e outra**, a resposta de antes sai da tela na hora, para ninguém entrar com ela. Se o servidor demora mais de 300 ms, aparece "Conferindo…".

**O mesmo QR parado na frente da câmera vale uma leitura só.** Ele volta a valer 3 segundos depois de sair dali, ou 1 segundo, se ficou sem resposta: aí a própria tela pede para ler de novo.

**Só vale o QR que aparece na tela.** A câmera enxerga mais do que cabe ali, e leria o ingresso de quem ainda está na fila. Se aparecem dois, vale o mais perto do meio.

**Quando a câmera não serve**, a tela inteira diz por quê:

| Estado | O que aparece |
|---|---|
| Sem permissão | "O app não pode usar a câmera" e "Abrir os ajustes". Na volta ela liga sozinha |
| Ocupada ou com defeito | "A câmera não abriu", "Outro app pode estar usando a câmera. Feche os outros e tente de novo.", com "Tentar de novo" |
| Não existe | "Este aparelho não tem câmera", "Use outro aparelho para ler os ingressos." |

Não há campo para digitar, porque o código tem 221 letras; leitor externo, que digita sozinho, é o RFM22.

## 8. iPhone e Android

O conteúdo e a ordem são os mesmos. Muda o que a pessoa já sabe fazer no aparelho dela:

| | iPhone | Android |
|---|---|---|
| Abas | Barra de abas, 11 px, sem fundo no ícone | Barra de navegação do Material, 12 px, com fundo no ícone |
| Título da tela | Centralizado na barra | À esquerda, ao lado da seta |
| Voltar | Gesto da borda esquerda | Gesto do sistema, com a prévia da tela de trás |
| Trocar de tela | Desliza de lado | A transição padrão do Material |
| Folha | Arrasta para baixo para fechar | Igual, e o voltar também fecha |
| Aviso passageiro | Faixa em cima das abas | Snackbar |
| Confirmar algo | Alerta do iOS | Diálogo do Material |
| Chave de ligar | A do iOS | A do Material |
| Letra do texto | San Francisco, 17 px | A do aparelho, 16 px |
| Compartilhar e voltar | Ícones do iOS | Ícones do Material |
| Login | Janela segura do iOS, sem guardar sessão | Aba do navegador |

## 9. Movimento e vibração

Movimento só para dizer que algo mudou: 120 ms para o toque, 200 ms para uma troca de estado, 300 ms para uma troca de tela.

**O momento do app é um só: o canhoto destaca.** Quando o pagamento é aprovado, o picote abre 2 px, o canhoto cai 9 px, gira 2,2° e para. Leva 0,4 segundo, junto com a vibração de sucesso. Quem abre o pedido mais tarde já encontra o canhoto destacado, sem a cena.

Com "reduzir movimento" ligado, tudo vira troca suave de 200 ms, e o canhoto já aparece destacado.

| Quando | Vibração |
|---|---|
| Escolheu ou tirou um assento | Toque leve |
| Perdeu um assento escolhido | Aviso |
| Chegou a vez, com o app aberto | Sucesso |
| Copiou o Pix | Toque leve |
| Pagamento aprovado | Sucesso |
| Portaria: VÁLIDO | Uma, curta |
| Portaria: qualquer outra resposta | Duas |

## 10. Acessibilidade

- **Tudo tem nome para o leitor de tela.** O assento é lido como "Fileira C, assento 7, R$ 180,00, livre". O cartão do evento é um botão só, lido na ordem título, data, local, preço. O que abre e fecha diz como está: "Fileira C, 2 livres, recolhido".
- **Cada tela diz o nome ao chegar**, e nunca o mesmo da anterior. Na barra dos assentos está escrito "Noite do Rock", como na página de onde a pessoa veio; para quem ouve, ela se chama "Assentos, Noite do Rock".
- **O mapa não é lido assento por assento.** São 5.000 botões invisíveis. Com o leitor ligado abre a lista (T5), e o mapa avisa que ela existe.
- **O número do assento não segue a letra do sistema**, porque não caberia no quadrado. Quem precisa dele maior aproxima com dois dedos, até o dobro, ou usa a lista, que segue.
- **O que muda sozinho é anunciado** sem roubar o foco: a posição na fila (só quando anda um lote), o aviso que ligou ou desligou, o assento perdido, o último lugar que foi embora ou voltou, o código do Pix que chegou, o pagamento aprovado e a resposta da portaria. A barra de pendência também, uma vez, quando aparece: quem reabre o app ouve o que ficou no meio. O relógio não é lido a cada segundo: avisa aos 5 minutos, a 1 minuto e no fim.
- **Texto até 200%.** A área de baixo cresce até metade da tela; daí em diante ela rola por dentro.
- **Alvos** de 44 px no iPhone e 48 px no Android, com 8 px entre eles.
- **Teclado e controle externo:** a ordem do foco segue a da tela, e o foco se vê.
- **Nada depende de um gesto difícil.** No mapa, um toque aproxima, a miniatura leva para outro pedaço, e a lista faz tudo sem mapa. No ingresso, o toque em "1 de 2" faz o mesmo que deslizar.

## 11. Telas largas

Vale o tamanho da janela, e não o nome do aparelho: metade de um tablet pode ser tão estreita quanto um celular.

| Tamanho da janela | O que muda |
|---|---|
| Até 599 dp de largura | Uma coluna, abas embaixo |
| 600 dp de largura em diante | Trilho do lado no lugar das abas. Os eventos vão para colunas, quantas couberem com 300 dp cada: duas num tablet em pé, três num deitado |
| 600 dp em diante, e mais larga que alta | T3, T4, T7 e T8 com a ação numa coluna à direita, da altura da tela |
| 840 dp de largura e 480 de altura em diante | O evento aberto de um lado, e a lista de eventos do outro |

**Em pé, a ação continua embaixo, mesmo no tablet.** Ali sobra altura, e é da largura que o mapa precisa: numa tela de 600 dp, uma coluna do lado tiraria quase metade dos assentos da vista.

**Quem mais ganha com a coluna é o celular deitado.** Com 412 dp de altura, a área de baixo do mapa deixava uma única fileira à vista.

**Na coluna vai tudo o que ajuda a decidir:** os setores com preço (T3), a miniatura e a legenda (T4), o resumo do pedido (T8). O botão fica parado no pé dela, e o que não couber rola por cima. O que foi escolhido (T4) e a conta (T7) ficam colados no botão: a soma se lê junto do total.

**A coluna já está lá enquanto a tela carrega,** vazia: quando o resto chega, a página não muda de largura. Se não há o que fazer, como num evento que não existe ou num prazo que acabou, não há coluna.

**O evento ao lado da lista** abre por cima das abas, como no celular: o trilho sai, e a lista entra no lugar dele com os mesmos filtros. Tocar em outro evento troca só o lado do evento. O X fecha o evento, e a lista volta a ocupar a tela inteira. O leitor de tela lê o evento primeiro. O celular deitado passa dos 840 dp, mas não tem altura para os dois; é dele que o limite de 480 fala.

A leitura da portaria, deitada, põe a câmera à esquerda e a resposta à direita.

## 12. Como o app fala

Frase curta, na ordem em que a pessoa precisa saber: o que aconteceu, o que isso muda, o que fazer. O botão diz o que vai acontecer ("Reservar 2 assentos", não "Continuar"). Hora em vez de duração quando a pessoa vai sair da tela. Nada de "Ops", ponto de exclamação em erro ou código de erro na tela.

A mensagem que vem do servidor já chega em pt-BR (`title` e `detail`) e aparece como veio. No aviso de uma linha vai só o `detail`, porque o `title` dele apenas dá nome ao tipo do problema ("Conflito"). O app só escreve as dele: sem internet, sem resposta e permissões.

## 13. O que eu supus

Nada disso trava o começo; se algum estiver errado, muda aqui antes de virar código.

1. **Fechar pedido não pede confirmação.** O pedido sem pagamento vence sozinho, então errar não custa nada.
2. **O lembrete do evento (RFM18) toca 3 horas antes.** Pode atrasar até 1 hora no Android, e tudo bem: não precisa da permissão de alarme.
3. **O ícone do app é o ingresso vermelhão com o E branco**, o mesmo do site. A abertura é o papel com esse desenho no meio.
4. **O modo demonstração (RFM27) diz que é demonstração** numa faixa na Conta. Dali também se corta a internet, para ver o que sobra do app sem ela; se chama uma multidão, para ver um evento esgotar; se acelera a fila; e se troca de cliente para portaria.
