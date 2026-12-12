package br.dev.erick.soldout.booking.listener;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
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
import java.time.Instant;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import tools.jackson.databind.json.JsonMapper;

class PaymentResultListenerTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();
    private static final UUID ORDER_ID = UUID.randomUUID();
    private static final UUID PAYMENT_ID = UUID.randomUUID();

    private final PaymentResultService results = mock(PaymentResultService.class);
    private final PaymentResultListener listener =
            new PaymentResultListener(results, JsonMapper.builder().build());

    @Test
    void handsAnApprovalToTheSaga() {
        listener.onPaymentResult(record("PaymentApproved", """
                {"orderId":"%s","paymentId":"%s","amount":396.00,"approvedAt":"2026-12-12T15:01:00Z"}
                """.formatted(ORDER_ID, PAYMENT_ID)));

        ArgumentCaptor<PaymentApprovedMessage> message = ArgumentCaptor.forClass(PaymentApprovedMessage.class);
        verify(results).approved(eq(MESSAGE_ID), message.capture());
        assertThat(message.getValue().orderId()).isEqualTo(ORDER_ID);
        assertThat(message.getValue().amount()).isEqualByComparingTo("396.00");
        assertThat(message.getValue().approvedAt()).isEqualTo(Instant.parse("2026-12-12T15:01:00Z"));
    }

    @Test
    void handsDeclinesAndRefundsToTheSaga() {
        listener.onPaymentResult(record("PaymentDeclined", """
                {"orderId":"%s","paymentId":"%s","reason":"CARD_DECLINED"}
                """.formatted(ORDER_ID, PAYMENT_ID)));
        listener.onPaymentResult(record("PaymentRefunded", """
                {"orderId":"%s","paymentId":"%s","amount":396.00,"refundedAt":"2026-12-12T15:20:00Z"}
                """.formatted(ORDER_ID, PAYMENT_ID)));

        verify(results).declined(MESSAGE_ID, new PaymentDeclinedMessage(ORDER_ID, PAYMENT_ID, "CARD_DECLINED"));
        verify(results).refunded(eq(MESSAGE_ID), any(PaymentRefundedMessage.class));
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

    private static ConsumerRecord<String, String> record(String type, String body) {
        ConsumerRecord<String, String> record = new ConsumerRecord<>("payment.events", 0, 0, ORDER_ID.toString(), body);
        record.headers()
                .add("message-id", MESSAGE_ID.toString().getBytes(UTF_8))
                .add("message-type", type.getBytes(UTF_8));
        return record;
    }
}
