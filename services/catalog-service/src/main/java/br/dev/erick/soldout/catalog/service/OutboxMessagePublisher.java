package br.dev.erick.soldout.catalog.service;

import br.dev.erick.soldout.catalog.model.OutboxMessage;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import java.time.Clock;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.json.JsonMapper;

/** Saves the message in the outbox table, in the caller's transaction; the relay takes it to Kafka. */
@Component
public class OutboxMessagePublisher implements MessagePublisher {

    private final OutboxMessageRepository repository;
    private final JsonMapper jsonMapper;
    private final TraceHandoff traces;
    private final Clock clock;

    public OutboxMessagePublisher(
            OutboxMessageRepository repository, JsonMapper jsonMapper, TraceHandoff traces, Clock clock) {
        this.repository = repository;
        this.jsonMapper = jsonMapper;
        this.traces = traces;
        this.clock = clock;
    }

    /**
     * The type is the record name without "Message": EventPublishedMessage travels as EventPublished. The message keeps
     * the current trace, so its delivery joins it.
     */
    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void publish(String topic, String key, Record message) {
        String type = message.getClass().getSimpleName().replaceFirst("Message$", "");
        String payload = jsonMapper.writeValueAsString(message);
        repository.save(new OutboxMessage(topic, key, type, payload, traces.current(), clock.instant()));
    }
}
