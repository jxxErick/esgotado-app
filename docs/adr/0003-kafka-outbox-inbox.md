# ADR 0003 — Kafka com outbox e inbox

**Status:** aceita · **Data:** 10/12/2026

## Contexto

Cada serviço tem o próprio banco. "Pedido criado" precisa virar mensagem **sempre** (senão o cliente nunca recebe o Pix) e uma mensagem repetida **nunca** pode cobrar ou vender duas vezes. Transação distribuída (2PC) está fora de questão.

## Decisão

- **Kafka** (KRaft, um broker em dev), um tópico por agregado e chave = id do agregado, para manter a ordem por pedido e por evento.
- **Outbox:** a mensagem de negócio é gravada na tabela `outbox_message` na mesma transação da mudança; um relay publica em ordem e marca como publicada. Um relay ativo por vez (`pg_try_advisory_xact_lock`), mesmo com duas instâncias.
- **Inbox:** o consumidor grava o `message-id` em `processed_message` na mesma transação do efeito; repetida é ignorada.
- **Exceção:** `SeatsChanged` (só para a tela) sai depois do commit, sem outbox. Perder uma não causa dano: o cliente recarrega o mapa.

**Por que Kafka e não RabbitMQ:** dá para reprocessar o histórico (replay), a ordem por chave vem de graça com partições, e é o que mais aparece nas vagas.

## Consequências

- **Bom:** nenhuma mensagem de negócio se perde e nenhuma tem efeito duplo; os serviços continuam funcionando com o outro fora do ar.
- **Custo:** latência do relay (~200 ms), uma tabela a mais por serviço e um job de limpeza.
