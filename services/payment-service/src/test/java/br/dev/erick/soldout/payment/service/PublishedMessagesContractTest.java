package br.dev.erick.soldout.payment.service;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.AMOUNT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CHARGE_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CUSTOMER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.ORDER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.approvedPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.awaitingPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.paymentProperties;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.pspProperties;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.signedWebhook;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.webhookBody;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

import br.dev.erick.soldout.contract.MessageContract;
import br.dev.erick.soldout.payment.MutableClock;
import br.dev.erick.soldout.payment.model.OutboxMessage;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.model.Refund;
import br.dev.erick.soldout.payment.repository.OutboxMessageRepository;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.repository.RefundRepository;
import br.dev.erick.soldout.payment.repository.WebhookReceiptRepository;
import io.micrometer.tracing.Tracer;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import tools.jackson.databind.json.JsonMapper;

/** The JSON payment leaves in the outbox follows the contracts booking reads (docs/02-design.md §4). */
class PublishedMessagesContractTest {

    private final WebhookReceiptRepository receipts = mock(WebhookReceiptRepository.class);
    private final PaymentRepository payments = mock(PaymentRepository.class);
    private final RefundRepository refunds = mock(RefundRepository.class);
    private final OutboxMessageRepository outbox = mock(OutboxMessageRepository.class);
    private final JsonMapper jsonMapper = JsonMapper.builder().build();
    private final MutableClock clock = new MutableClock(NOW);
    private final WebhookService service = new WebhookService(
            new WebhookVerifier(pspProperties(), paymentProperties(), clock),
            receipts,
            payments,
            refunds,
            new OutboxMessagePublisher(outbox, jsonMapper, new TraceHandoff(Tracer.NOOP), clock),
            jsonMapper,
            clock);

    @Test
    void paymentApproved() {
        theBankSays("charge.paid", awaitingPix());

        assertLeftInTheOutbox("PaymentApproved");
    }

    @Test
    void paymentDeclined() {
        theBankSays(
                "charge.declined",
                Payment.register(ORDER_ID, CUSTOMER_ID, AMOUNT, PaymentMethod.CARD, NOW.plusSeconds(600), NOW, NOW));

        assertLeftInTheOutbox("PaymentDeclined");
    }

    @Test
    void paymentRefunded() {
        Payment payment = approvedPix();
        given(refunds.findLockedByPaymentId(payment.getId()))
                .willReturn(Optional.of(Refund.request(payment, "ORDER_EXPIRED", NOW, NOW)));

        theBankSays("charge.refunded", payment);

        assertLeftInTheOutbox("PaymentRefunded");
    }

    private void theBankSays(String type, Payment payment) {
        given(receipts.markReceived(any(), anyString(), anyString(), any())).willReturn(1);
        given(payments.findLockedByOrderId(ORDER_ID)).willReturn(Optional.of(payment));
        UUID webhookId = UUID.randomUUID();

        service.receive(signedWebhook(webhookId, webhookBody(webhookId, type, CHARGE_ID, ORDER_ID), NOW));
    }

    private void assertLeftInTheOutbox(String messageType) {
        ArgumentCaptor<OutboxMessage> sent = ArgumentCaptor.captor();
        verify(outbox).save(sent.capture());
        assertThat(sent.getValue().getMessageType()).isEqualTo(messageType);
        assertThat(MessageContract.of(messageType).violations(sent.getValue().getPayload()))
                .isEmpty();
    }
}
