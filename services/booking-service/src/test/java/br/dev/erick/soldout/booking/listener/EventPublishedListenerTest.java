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
import br.dev.erick.soldout.contract.MessageContract;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.json.JSONException;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.skyscreamer.jsonassert.JSONAssert;
import org.skyscreamer.jsonassert.JSONCompareMode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

class EventPublishedListenerTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();
    private static final UUID EVENT_ID = UUID.randomUUID();

    private static final String BODY = MessageContract.of("EventPublished").example();

    private final JsonMapper jsonMapper = JsonMapper.builder().build();
    private final EventSaleService eventSales = mock(EventSaleService.class);
    private final EventPublishedListener listener = new EventPublishedListener(eventSales, jsonMapper);

    @Test
    void opensTheSalesWithEveryFieldOfTheContractButTheCategory() throws JSONException {
        listener.onEventPublished(record("EventPublished", MESSAGE_ID.toString(), BODY));

        ArgumentCaptor<EventPublishedMessage> message = ArgumentCaptor.captor();
        verify(eventSales).openSale(eq(MESSAGE_ID), message.capture());
        ObjectNode expected = (ObjectNode) jsonMapper.readTree(BODY);
        // Booking sells the event whatever its category is
        expected.remove("category");
        JSONAssert.assertEquals(
                expected.toString(), jsonMapper.writeValueAsString(message.getValue()), JSONCompareMode.STRICT);
        assertThat(message.getValue().seatCount()).isEqualTo(2);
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
