# ADR 0005 — Contratos das mensagens em JSON Schema, conferidos nos testes

**Status:** aceita · **Data:** 22/12/2026

## Contexto

Os serviços conversam por Kafka e nenhum compartilha classe com outro: cada um tem o seu `record` da mesma mensagem ([ADR 0001](0001-three-microservices.md)). O contrato eram os exemplos do design, e cada serviço testava o seu lado com JSON digitado à mão, conferindo só alguns campos. Um campo renomeado em quem publica podia passar em todos os testes e só aparecer com a stack de pé, quando o outro serviço não o achasse.

## Decisão

- Cada mensagem tem um **JSON Schema** (draft 2020-12) com um exemplo dentro, em `message-contracts/src/main/resources/contracts/`. O nome do arquivo é o do cabeçalho `message-type`.
- O módulo `message-contracts` só entra nos **testes**, como o `architecture-rules`. Em produção, nenhum serviço ganha código em comum.
- **Quem publica** é testado do service até a outbox, e o JSON gravado lá tem que seguir o contrato. O contrato não aceita campo a mais: tudo o que viaja está escrito nele.
- **Quem lê** recebe o exemplo do contrato pelo listener de verdade, e o que chega ao service tem que ser o exemplo inteiro, sem campo perdido, renomeado ou inventado. O que o serviço ignora de propósito fica escrito no teste (o booking não usa a categoria do evento).
- **Todo campo é obrigatório.** Quem lê não precisa adivinhar se ele vem.

## Alternativas descartadas

| Alternativa | Por que não |
|---|---|
| Uma biblioteca com os `record` das mensagens | Amarra os serviços: mudar um campo obriga a atualizar e subir todos juntos |
| Avro ou Protobuf com Schema Registry | Mais um container na stack, e a mensagem deixa de ser legível no tópico e no banco |
| Pact | Pede um broker e mais um passo no CI. Vale com um repositório por serviço; aqui os três estão no mesmo |
| Conferir o contrato em produção, a cada mensagem | Custo em toda mensagem por um erro que o build já pega |

## Consequências

- **Bom:** mudar uma mensagem começa pelo contrato, e o build mostra quem ficou para trás, dos dois lados. Um valor novo (forma de pagamento, categoria, motivo de estorno) também tem que passar por ele.
- **Custo:** um arquivo a mais por mensagem, e a imagem de cada serviço copia o módulo para montar.
- **Não cobre:** o tópico, a chave e os outros cabeçalhos. Eles continuam na tabela do [design, §4](../02-design.md#4-mensagens) e nos testes de integração.
