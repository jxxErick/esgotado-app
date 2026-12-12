package br.dev.erick.soldout.payment.listener;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.payment.dto.OrderExpiredMessage;
import br.dev.erick.soldout.payment.dto.OrderPlacedMessage;
import br.dev.erick.soldout.payment.dto.RefundRequestedMessage;
import br.dev.erick.soldout.payment.exception.InvalidMessageException;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.service.PaymentService;
import br.dev.erick.soldout.payment.service.RefundService;
import java.time.Instant;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import tools.jackson.databind.json.JsonMapper;

class OrderEventsListenerTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();
    private static final UUID ORDER_ID = UUID.randomUUID();

    private final PaymentService payments = mock(PaymentService.class);
    private final RefundService refunds = mock(RefundService.class);
    private final OrderEventsListener listener =
            new OrderEventsListener(payments, refunds, JsonMapper.builder().build());

    @Test
    void aPlacedOrderGoesToThePayments() {
        UUID customerId = UUID.randomUUID();
        listener.onOrderEvent(record("OrderPlaced", """
                {"orderId":"%s","customerId":"%s","eventId":"%s","amount":396.00,"paymentMethod":"PIX",\
                "expiresAt":"2026-12-12T15:10:00Z"}""".formatted(ORDER_ID, customerId, UUID.randomUUID())));

        ArgumentCaptor<OrderPlacedMessage> message = ArgumentCaptor.forClass(OrderPlacedMessage.class);
        verify(payments).orderPlaced(eq(MESSAGE_ID), message.capture());
        assertThat(message.getValue().orderId()).isEqualTo(ORDER_ID);
        assertThat(message.getValue().customerId()).isEqualTo(customerId);
        assertThat(message.getValue().amount()).isEqualByComparingTo("396.00");
        assertThat(message.getValue().paymentMethod()).isEqualTo(PaymentMethod.PIX);
        assertThat(message.getValue().expiresAt()).isEqualTo(Instant.parse("2026-12-12T15:10:00Z"));
    }

    @Test
    void anExpiredOrderAndARefundRequestGoWhereTheyBelong() {
        listener.onOrderEvent(record("OrderExpired", """
                {"orderId":"%s"}""".formatted(ORDER_ID)));
        listener.onOrderEvent(record("RefundRequested", """
                {"orderId":"%s","reason":"ORDER_EXPIRED"}""".formatted(ORDER_ID)));

        verify(payments).orderExpired(MESSAGE_ID, new OrderExpiredMessage(ORDER_ID));
        verify(refunds).refundRequested(MESSAGE_ID, new RefundRequestedMessage(ORDER_ID, "ORDER_EXPIRED"));
    }

    @Test
    void leavesOtherOrderMessagesAlone() {
        listener.onOrderEvent(record("OrderConfirmed", "{}"));

        verifyNoInteractions(payments, refunds);
    }

    @Test
    void rejectsWhatItCannotRead() {
        ConsumerRecord<String, String> withoutType = new ConsumerRecord<>("order.events", 0, 0, "key", "{}");
        ConsumerRecord<String, String> badId = record("OrderExpired", "{}");
        badId.headers().remove("message-id").add("message-id", "not-a-uuid".getBytes(UTF_8));

        assertThatThrownBy(() -> listener.onOrderEvent(withoutType))
                .isInstanceOf(InvalidMessageException.class)
                .hasMessage("The message has no message-type header");
        assertThatThrownBy(() -> listener.onOrderEvent(badId))
                .isInstanceOf(InvalidMessageException.class)
                .hasMessage("The message-id header is not a UUID");
        assertThatThrownBy(() -> listener.onOrderEvent(record("OrderPlaced", "{oops")))
                .isInstanceOf(InvalidMessageException.class);
        verifyNoInteractions(payments, refunds);
    }

    private static ConsumerRecord<String, String> record(String type, String body) {
        ConsumerRecord<String, String> record = new ConsumerRecord<>("order.events", 0, 0, ORDER_ID.toString(), body);
        record.headers()
                .add("message-id", MESSAGE_ID.toString().getBytes(UTF_8))
                .add("message-type", type.getBytes(UTF_8));
        return record;
    }
}
