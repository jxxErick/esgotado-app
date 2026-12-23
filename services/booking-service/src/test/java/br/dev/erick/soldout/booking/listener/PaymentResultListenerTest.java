package br.dev.erick.soldout.booking.listener;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.booking.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.booking.dto.PaymentDeclinedMessage;
import br.dev.erick.soldout.booking.dto.PaymentRefundedMessage;
import br.dev.erick.soldout.booking.exception.InvalidMessageException;
import br.dev.erick.soldout.booking.service.PaymentResultService;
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

class PaymentResultListenerTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();

    private final JsonMapper jsonMapper = JsonMapper.builder().build();
    private final PaymentResultService results = mock(PaymentResultService.class);
    private final PaymentResultListener listener = new PaymentResultListener(results, jsonMapper);

    @Test
    void handsAnApprovalToTheSaga() throws JSONException {
        listener.onPaymentResult(exampleOf("PaymentApproved"));

        ArgumentCaptor<PaymentApprovedMessage> message = ArgumentCaptor.captor();
        verify(results).approved(eq(MESSAGE_ID), message.capture());
        assertReadInFull("PaymentApproved", message.getValue());
    }

    @Test
    void handsADeclineToTheSaga() throws JSONException {
        listener.onPaymentResult(exampleOf("PaymentDeclined"));

        ArgumentCaptor<PaymentDeclinedMessage> message = ArgumentCaptor.captor();
        verify(results).declined(eq(MESSAGE_ID), message.capture());
        assertReadInFull("PaymentDeclined", message.getValue());
    }

    @Test
    void handsARefundToTheSaga() throws JSONException {
        listener.onPaymentResult(exampleOf("PaymentRefunded"));

        ArgumentCaptor<PaymentRefundedMessage> message = ArgumentCaptor.captor();
        verify(results).refunded(eq(MESSAGE_ID), message.capture());
        assertReadInFull("PaymentRefunded", message.getValue());
    }

    /** The services are deployed one at a time: payment may already send a field booking has not heard of. */
    @Test
    void ignoresAFieldItDoesNotKnow() {
        ObjectNode approval = (ObjectNode)
                jsonMapper.readTree(MessageContract.of("PaymentApproved").example());
        approval.put("installments", 3);

        listener.onPaymentResult(record("PaymentApproved", approval.toString()));

        verify(results).approved(eq(MESSAGE_ID), any(PaymentApprovedMessage.class));
    }

    @Test
    void leavesOtherPaymentMessagesAlone() {
        listener.onPaymentResult(record("PaymentCreated", "{}"));

        verifyNoInteractions(results);
    }

    @Test
    void rejectsWhatItCannotRead() {
        ConsumerRecord<String, String> withoutType = new ConsumerRecord<>("payment.events", 0, 0, "key", "{}");

        assertThatThrownBy(() -> listener.onPaymentResult(withoutType))
                .isInstanceOf(InvalidMessageException.class)
                .hasMessage("The message has no message-type header");
        assertThatThrownBy(() -> listener.onPaymentResult(record("PaymentApproved", "{oops")))
                .isInstanceOf(InvalidMessageException.class);
        verifyNoInteractions(results);
    }

    private static ConsumerRecord<String, String> exampleOf(String type) {
        return record(type, MessageContract.of(type).example());
    }

    /** Written back as JSON, what booking read is the contract's example: no field lost, renamed or made up. */
    private void assertReadInFull(String type, Record message) throws JSONException {
        JSONAssert.assertEquals(
                MessageContract.of(type).example(), jsonMapper.writeValueAsString(message), JSONCompareMode.STRICT);
    }

    private static ConsumerRecord<String, String> record(String type, String body) {
        ConsumerRecord<String, String> record = new ConsumerRecord<>("payment.events", 0, 0, "order-id", body);
        record.headers()
                .add("message-id", MESSAGE_ID.toString().getBytes(UTF_8))
                .add("message-type", type.getBytes(UTF_8));
        return record;
    }
}
