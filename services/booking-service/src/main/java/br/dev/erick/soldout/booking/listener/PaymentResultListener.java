package br.dev.erick.soldout.booking.listener;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.booking.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.booking.dto.PaymentDeclinedMessage;
import br.dev.erick.soldout.booking.dto.PaymentRefundedMessage;
import br.dev.erick.soldout.booking.exception.InvalidMessageException;
import br.dev.erick.soldout.booking.service.PaymentResultService;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.common.header.Header;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/**
 * Reads the payment results (T3.5). One listener for the whole topic keeps the messages of an order in the order the
 * payment service sent them, since they share the order id as key and so the partition.
 */
@Component
public class PaymentResultListener {

    private final PaymentResultService results;
    private final JsonMapper jsonMapper;

    public PaymentResultListener(PaymentResultService results, JsonMapper jsonMapper) {
        this.results = results;
        this.jsonMapper = jsonMapper;
    }

    @KafkaListener(topics = PaymentApprovedMessage.TOPIC)
    public void onPaymentResult(ConsumerRecord<String, String> record) {
        switch (header(record, "message-type")) {
            case PaymentApprovedMessage.TYPE ->
                results.approved(messageId(record), body(record, PaymentApprovedMessage.class));
            case PaymentDeclinedMessage.TYPE ->
                results.declined(messageId(record), body(record, PaymentDeclinedMessage.class));
            case PaymentRefundedMessage.TYPE ->
                results.refunded(messageId(record), body(record, PaymentRefundedMessage.class));
            default -> {
                // Other payment messages are not booking's business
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
