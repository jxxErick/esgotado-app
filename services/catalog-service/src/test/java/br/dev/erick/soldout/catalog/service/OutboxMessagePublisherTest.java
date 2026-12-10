package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;

import br.dev.erick.soldout.catalog.model.OutboxMessage;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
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
        OutboxMessagePublisher publisher = new OutboxMessagePublisher(repository, jsonMapper, CLOCK);
        UUID eventId = UUID.randomUUID();

        publisher.publish("catalog.events", eventId.toString(), new TicketSoldMessage(eventId, "Noite do Rock"));

        verify(repository).save(saved.capture());
        OutboxMessage message = saved.getValue();
        assertThat(message.getTopic()).isEqualTo("catalog.events");
        assertThat(message.getMessageKey()).isEqualTo(eventId.toString());
        assertThat(message.getMessageType()).isEqualTo("TicketSold");
        assertThat(message.getCreatedAt()).isEqualTo(NOW);
        assertThat(message.isPublished()).isFalse();
        JsonNode payload = jsonMapper.readTree(message.getPayload());
        assertThat(payload.get("eventId").asString()).isEqualTo(eventId.toString());
        assertThat(payload.get("title").asString()).isEqualTo("Noite do Rock");
    }
}
