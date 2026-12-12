package br.dev.erick.soldout.payment.listener;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.payment.dto.OrderExpiredMessage;
import br.dev.erick.soldout.payment.dto.OrderPlacedMessage;
import br.dev.erick.soldout.payment.dto.RefundRequestedMessage;
import br.dev.erick.soldout.payment.exception.InvalidMessageException;
import br.dev.erick.soldout.payment.service.PaymentService;
import br.dev.erick.soldout.payment.service.RefundService;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.common.header.Header;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/**
 * Reads booking's order messages (T3.3, T3.6, T3.7). One listener for the whole topic keeps each order's messages in
 * the order booking sent them, since they share the order id as key and so the partition: an OrderExpired never
 * overtakes the OrderPlaced it ends.
 */
@Component
public class OrderEventsListener {

    private final PaymentService payments;
    private final RefundService refunds;
    private final JsonMapper jsonMapper;

    public OrderEventsListener(PaymentService payments, RefundService refunds, JsonMapper jsonMapper) {
        this.payments = payments;
        this.refunds = refunds;
        this.jsonMapper = jsonMapper;
    }

    @KafkaListener(topics = OrderPlacedMessage.TOPIC)
    public void onOrderEvent(ConsumerRecord<String, String> record) {
        switch (header(record, "message-type")) {
            case OrderPlacedMessage.TYPE ->
                payments.orderPlaced(messageId(record), body(record, OrderPlacedMessage.class));
            case OrderExpiredMessage.TYPE ->
                payments.orderExpired(messageId(record), body(record, OrderExpiredMessage.class));
            case RefundRequestedMessage.TYPE ->
                refunds.refundRequested(messageId(record), body(record, RefundRequestedMessage.class));
            default -> {
                // Other order messages are not payment's business
            }
        }
    }

    private static UUID messageId(ConsumerRecord<String, String> record) {
        try {
            return UUID.fromString(header(record, "message-id"));
        } catch (IllegalArgumentException invalidId) {
            throw new InvalidMessageException("The message-id header is not a UUID", invalidId);
        }
    }

    private <T> T body(ConsumerRecord<String, String> record, Class<T> type) {
        try {
            return jsonMapper.readValue(record.value(), type);
        } catch (JacksonException unreadable) {
            throw new InvalidMessageException(type.getSimpleName() + " body does not match the contract", unreadable);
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
