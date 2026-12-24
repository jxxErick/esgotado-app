# ADR 0009 — O aviso da vez é agendado no próprio aparelho

**Status:** proposta, junto com as specs do app · **Data:** 24/12/2026

## Contexto

O maior motivo do app é avisar quando chega a vez na fila, com o app fechado (RFM08). O jeito comum é o push: o servidor manda, o Google ou a Apple entregam. Isso pede uma conta no Firebase, uma tabela de aparelhos, um consumidor de "a fila andou" no backend e, no iPhone, a conta paga da Apple (US$ 99 por ano).

A fila do Esgotado tem uma coisa que a maioria não tem: ela anda em lotes de tamanho e ritmo fixos, e ninguém sai dela pelo meio. Quem está na posição 4.512 sabe em qual lote entra. A espera que a API devolve é uma conta, não um palpite.

## Decisão

- Ao receber a posição, o app **agenda um aviso local** para a hora da vez mais 3 segundos. O sistema mostra na hora, sem internet e com o app fechado.
- Cada resposta nova da fila troca o aviso pelo da hora nova. Quando a pessoa entra na vez com o app aberto, ele é cancelado.
- No Android, o app pede a permissão **"Alarmes e lembretes"**, explicando por quê. Ela vem desligada a partir do Android 14, e sem ela o alarme pode sair [até 1 hora depois](https://developer.android.com/develop/background-work/services/alarms), ou mais com a economia de bateria ligada.
- **Tocar no aviso não abre o mapa direto:** pergunta ao servidor. Quem decide se a vez chegou continua sendo ele.
- Quem agenda é a interface `NoticeRepository`. Um push, no futuro, é outra implementação dela.

## Alternativas descartadas

| Alternativa | Por que não |
|---|---|
| Push (FCM e APNs) já na v1 | Custa a conta da Apple, um serviço de fora e três peças no backend para chegar no mesmo segundo que a conta já dá. Fica no backlog (RFM28), porque ganha quando a fila para ou muda de ritmo |
| Perguntar ao servidor em segundo plano | O Android deixa no máximo de 15 em 15 minutos, e o iPhone, quando quiser. O passe inteiro cabe nesse vão |
| Serviço em primeiro plano no Android | Gasta bateria com uma notificação presa na tela, e não existe no iPhone |
| Atividade ao vivo na tela bloqueada do iPhone | Bonita, mas precisa de código em Swift e de push para se atualizar com o app fechado |

## Consequências

- **Bom:** funciona nos dois sistemas, sem conta paga, sem servidor novo e sem mandar nada da pessoa para terceiros.
- **Bom:** se a internet cair enquanto ela espera, o aviso sai do mesmo jeito.
- **Limite:** se o servidor ficar parado no meio da espera, o aviso sai cedo. A tela então mostra a posição e a hora nova, e o app agenda de novo.
- **Limite:** alguns fabricantes de Android matam alarmes para poupar bateria. O app não tem como garantir, e a tela da fila diz a hora da vez para a pessoa não depender só do aviso.
- **Limite:** o texto diz até que horas o passe vale, e a API só informa isso quando a vez chega. Até lá o app usa os 15 minutos do `application.yml` do booking. Se esse número mudar lá, muda aqui.
