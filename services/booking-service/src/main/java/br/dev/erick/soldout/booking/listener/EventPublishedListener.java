package br.dev.erick.soldout.booking.listener;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.exception.InvalidMessageException;
import br.dev.erick.soldout.booking.service.EventSaleService;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.common.header.Header;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/** Opens the sales when the catalog publishes an event (T2.2). It only translates the message. */
@Component
public class EventPublishedListener {

    private final EventSaleService eventSales;
    private final JsonMapper jsonMapper;

    public EventPublishedListener(EventSaleService eventSales, JsonMapper jsonMapper) {
        this.eventSales = eventSales;
        this.jsonMapper = jsonMapper;
    }

    @KafkaListener(topics = EventPublishedMessage.TOPIC)
    public void onEventPublished(ConsumerRecord<String, String> record) {
        if (!EventPublishedMessage.TYPE.equals(header(record, "message-type"))) {
            // The topic may carry other catalog messages later; booking only acts on this one
            return;
        }
        eventSales.openSale(messageId(record), body(record));
    }

    private static UUID messageId(ConsumerRecord<String, String> record) {
        try {
            return UUID.fromString(header(record, "message-id"));
        } catch (IllegalArgumentException invalidId) {
            throw new InvalidMessageException("The message-id header is not a UUID", invalidId);
        }
    }

    private EventPublishedMessage body(ConsumerRecord<String, String> record) {
        try {
            return jsonMapper.readValue(record.value(), EventPublishedMessage.class);
        } catch (JacksonException unreadable) {
            throw new InvalidMessageException("EventPublished body does not match the contract", unreadable);
        }
    }

    private static String header(ConsumerRecord<String, String> record, String name) {
        Header header = record.headers().lastHeader(name);
        if (header == null) {
            throw new InvalidMessageException("The message has no " + name + " header");
        }
        return new String(header.value(), UTF_8);
    }
}
