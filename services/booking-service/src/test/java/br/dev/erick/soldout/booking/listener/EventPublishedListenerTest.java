package br.dev.erick.soldout.booking.listener;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.exception.InvalidMessageException;
import br.dev.erick.soldout.booking.service.EventSaleService;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import tools.jackson.databind.json.JsonMapper;

class EventPublishedListenerTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();
    private static final UUID EVENT_ID = UUID.randomUUID();

    /** The catalog's message, with fields booking does not read (category). */
    private static final String BODY = """
            {"eventId":"%s","organizerId":"%s","title":"Banda X","category":"SHOW",
             "venueName":"Arena Centro","city":"São Paulo","startsAt":"2027-03-20T23:00:00Z","maxSeatsPerOrder":4,
             "waitingRoom":{"enabled":true,"batchSize":50,"intervalSeconds":10},
             "sectors":[{"sectorId":"%s","name":"Pista","price":180.00,
                         "seats":[{"seatId":"%s","row":"A","number":1}]}]}
            """.formatted(EVENT_ID, UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID());

    private final EventSaleService eventSales = mock(EventSaleService.class);
    private final EventPublishedListener listener =
            new EventPublishedListener(eventSales, JsonMapper.builder().build());

    @Test
    void opensTheSalesWithTheMessageIdAndBody() {
        listener.onEventPublished(record("EventPublished", MESSAGE_ID.toString(), BODY));

        ArgumentCaptor<EventPublishedMessage> message = ArgumentCaptor.forClass(EventPublishedMessage.class);
        verify(eventSales).openSale(eq(MESSAGE_ID), message.capture());
        assertThat(message.getValue().eventId()).isEqualTo(EVENT_ID);
        assertThat(message.getValue().startsAt()).isEqualTo(Instant.parse("2027-03-20T23:00:00Z"));
        assertThat(message.getValue().waitingRoom().batchSize()).isEqualTo(50);
        assertThat(message.getValue().sectors().getFirst().price()).isEqualByComparingTo(new BigDecimal("180"));
        assertThat(message.getValue().seatCount()).isEqualTo(1);
    }

    @Test
    void leavesOtherCatalogMessagesAlone() {
        listener.onEventPublished(record("EventCancelled", MESSAGE_ID.toString(), "{}"));

        verifyNoInteractions(eventSales);
    }

    @Test
    void rejectsAMessageWithoutAUsableId() {
        assertThatThrownBy(() -> listener.onEventPublished(record("EventPublished", "not-a-uuid", BODY)))
                .isInstanceOf(InvalidMessageException.class);
        ConsumerRecord<String, String> withoutId = new ConsumerRecord<>("catalog.events", 0, 0, "key", BODY);
        withoutId.headers().add("message-type", "EventPublished".getBytes(UTF_8));
        assertThatThrownBy(() -> listener.onEventPublished(withoutId))
                .isInstanceOf(InvalidMessageException.class)
                .hasMessage("The message has no message-id header");
        verifyNoInteractions(eventSales);
    }

    @Test
    void rejectsABodyOutsideTheContract() {
        assertThatThrownBy(() -> listener.onEventPublished(record("EventPublished", MESSAGE_ID.toString(), "{oops")))
                .isInstanceOf(InvalidMessageException.class);
        assertThatThrownBy(() -> listener.onEventPublished(
                        record("EventPublished", MESSAGE_ID.toString(), "{\"eventId\":\"" + EVENT_ID + "\"}")))
                .isInstanceOf(InvalidMessageException.class);
        verify(eventSales, never()).openSale(any(), any());
    }

    private static ConsumerRecord<String, String> record(String type, String messageId, String body) {
        ConsumerRecord<String, String> record = new ConsumerRecord<>("catalog.events", 0, 0, EVENT_ID.toString(), body);
        record.headers().add("message-id", messageId.getBytes(UTF_8)).add("message-type", type.getBytes(UTF_8));
        return record;
    }
}
