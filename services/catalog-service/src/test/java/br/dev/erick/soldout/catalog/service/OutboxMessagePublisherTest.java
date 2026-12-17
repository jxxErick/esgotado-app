package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;

import br.dev.erick.soldout.catalog.model.OutboxMessage;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.Tracer;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Captor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@ExtendWith(MockitoExtension.class)
class OutboxMessagePublisherTest {

    record TicketSoldMessage(UUID eventId, String title) {}

    @Mock
    private OutboxMessageRepository repository;

    @Captor
    private ArgumentCaptor<OutboxMessage> saved;

    private final JsonMapper jsonMapper = JsonMapper.builder().build();

    @Test
    void savesTheMessageForTheRelayWithItsType() {
        OutboxMessagePublisher publisher =
                new OutboxMessagePublisher(repository, jsonMapper, new TraceHandoff(Tracer.NOOP), CLOCK);
        UUID eventId = UUID.randomUUID();

        publisher.publish("catalog.events", eventId.toString(), new TicketSoldMessage(eventId, "Noite do Rock"));

        verify(repository).save(saved.capture());
        OutboxMessage message = saved.getValue();
        assertThat(message.getTopic()).isEqualTo("catalog.events");
        assertThat(message.getMessageKey()).isEqualTo(eventId.toString());
        assertThat(message.getMessageType()).isEqualTo("TicketSold");
        assertThat(message.getCreatedAt()).isEqualTo(NOW);
        assertThat(message.isPublished()).isFalse();
        assertThat(message.getTraceparent()).isNull();
        JsonNode payload = jsonMapper.readTree(message.getPayload());
        assertThat(payload.get("eventId").asString()).isEqualTo(eventId.toString());
        assertThat(payload.get("title").asString()).isEqualTo("Noite do Rock");
    }

    @Test
    void keepsTheTraceThatWroteTheMessageSoItsDeliveryJoinsIt() {
        Tracer tracer = TestTracing.tracer();
        OutboxMessagePublisher publisher =
                new OutboxMessagePublisher(repository, jsonMapper, new TraceHandoff(tracer), CLOCK);
        UUID eventId = UUID.randomUUID();
        Span request = tracer.nextSpan().name("publish event").start();

        try (Tracer.SpanInScope scope = tracer.withSpan(request)) {
            publisher.publish("catalog.events", eventId.toString(), new TicketSoldMessage(eventId, "Noite do Rock"));
        } finally {
            request.end();
        }

        verify(repository).save(saved.capture());
        assertThat(saved.getValue().getTraceparent())
                .isEqualTo("00-" + request.context().traceId() + "-"
                        + request.context().spanId() + "-01");
    }
}
