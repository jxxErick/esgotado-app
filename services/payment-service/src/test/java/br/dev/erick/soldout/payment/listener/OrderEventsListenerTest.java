package br.dev.erick.soldout.payment.listener;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.contract.MessageContract;
import br.dev.erick.soldout.payment.dto.OrderExpiredMessage;
import br.dev.erick.soldout.payment.dto.OrderPlacedMessage;
import br.dev.erick.soldout.payment.dto.RefundRequestedMessage;
import br.dev.erick.soldout.payment.exception.InvalidMessageException;
import br.dev.erick.soldout.payment.service.PaymentService;
import br.dev.erick.soldout.payment.service.RefundService;
import java.util.List;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.json.JSONException;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.mockito.ArgumentCaptor;
import org.skyscreamer.jsonassert.JSONAssert;
import org.skyscreamer.jsonassert.JSONCompareMode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

class OrderEventsListenerTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();

    private final JsonMapper jsonMapper = JsonMapper.builder().build();
    private final PaymentService payments = mock(PaymentService.class);
    private final RefundService refunds = mock(RefundService.class);
    private final OrderEventsListener listener = new OrderEventsListener(payments, refunds, jsonMapper);

    @Test
    void aPlacedOrderGoesToThePayments() throws JSONException {
        listener.onOrderEvent(exampleOf("OrderPlaced"));

        ArgumentCaptor<OrderPlacedMessage> message = ArgumentCaptor.captor();
        verify(payments).orderPlaced(eq(MESSAGE_ID), message.capture());
        assertReadInFull("OrderPlaced", message.getValue());
    }

    static List<String> paymentMethods() {
        return MessageContract.of("OrderPlaced").valuesOf("paymentMethod");
    }

    /** One that payment does not know would send the order to the dead letters. */
    @ParameterizedTest
    @MethodSource("paymentMethods")
    void readsEveryPaymentMethodBookingMaySend(String method) {
        ObjectNode order = (ObjectNode)
                jsonMapper.readTree(MessageContract.of("OrderPlaced").example());
        order.put("paymentMethod", method);

        listener.onOrderEvent(record("OrderPlaced", order.toString()));

        ArgumentCaptor<OrderPlacedMessage> message = ArgumentCaptor.captor();
        verify(payments).orderPlaced(eq(MESSAGE_ID), message.capture());
        assertThat(message.getValue().paymentMethod()).hasToString(method);
    }

    @Test
    void anExpiredOrderGoesToThePayments() throws JSONException {
        listener.onOrderEvent(exampleOf("OrderExpired"));

        ArgumentCaptor<OrderExpiredMessage> message = ArgumentCaptor.captor();
        verify(payments).orderExpired(eq(MESSAGE_ID), message.capture());
        assertReadInFull("OrderExpired", message.getValue());
    }

    @Test
    void aRefundRequestGoesToTheRefunds() throws JSONException {
        listener.onOrderEvent(exampleOf("RefundRequested"));

        ArgumentCaptor<RefundRequestedMessage> message = ArgumentCaptor.captor();
        verify(refunds).refundRequested(eq(MESSAGE_ID), message.capture());
        assertReadInFull("RefundRequested", message.getValue());
    }

    /** The services are deployed one at a time: booking may already send a field payment has not heard of. */
    @Test
    void ignoresAFieldItDoesNotKnow() {
        ObjectNode order = (ObjectNode)
                jsonMapper.readTree(MessageContract.of("OrderPlaced").example());
        order.put("couponCode", "ESGOTADO10");

        listener.onOrderEvent(record("OrderPlaced", order.toString()));

        verify(payments).orderPlaced(eq(MESSAGE_ID), any(OrderPlacedMessage.class));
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

    private static ConsumerRecord<String, String> exampleOf(String type) {
        return record(type, MessageContract.of(type).example());
    }

    /** Written back as JSON, what payment read is the contract's example: no field lost, renamed or made up. */
    private void assertReadInFull(String type, Record message) throws JSONException {
        JSONAssert.assertEquals(
                MessageContract.of(type).example(), jsonMapper.writeValueAsString(message), JSONCompareMode.STRICT);
    }

    private static ConsumerRecord<String, String> record(String type, String body) {
        ConsumerRecord<String, String> record = new ConsumerRecord<>("order.events", 0, 0, "order-id", body);
        record.headers()
                .add("message-id", MESSAGE_ID.toString().getBytes(UTF_8))
                .add("message-type", type.getBytes(UTF_8));
        return record;
    }
}
