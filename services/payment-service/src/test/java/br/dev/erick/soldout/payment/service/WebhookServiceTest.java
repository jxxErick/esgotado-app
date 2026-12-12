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
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.payment.MutableClock;
import br.dev.erick.soldout.payment.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.payment.dto.PaymentDeclinedMessage;
import br.dev.erick.soldout.payment.dto.PaymentRefundedMessage;
import br.dev.erick.soldout.payment.exception.BusinessRuleException;
import br.dev.erick.soldout.payment.exception.InvalidWebhookException;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.model.PaymentStatus;
import br.dev.erick.soldout.payment.model.ReceivedWebhook;
import br.dev.erick.soldout.payment.model.Refund;
import br.dev.erick.soldout.payment.model.RefundStatus;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.repository.RefundRepository;
import br.dev.erick.soldout.payment.repository.WebhookReceiptRepository;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class WebhookServiceTest {

    private final WebhookReceiptRepository receipts = mock(WebhookReceiptRepository.class);
    private final PaymentRepository payments = mock(PaymentRepository.class);
    private final RefundRepository refunds = mock(RefundRepository.class);
    private final MessagePublisher publisher = mock(MessagePublisher.class);
    private final MutableClock clock = new MutableClock(NOW);
    private final WebhookService service = new WebhookService(
            new WebhookVerifier(pspProperties(), paymentProperties(), clock),
            receipts,
            payments,
            refunds,
            publisher,
            JsonMapper.builder().build(),
            clock);

    @Test
    void aPaidChargeApprovesThePaymentAndTellsBooking() {
        Payment payment = stored(awaitingPix());

        service.receive(webhook("charge.paid"));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        verify(publisher)
                .publish(
                        "payment.events",
                        ORDER_ID.toString(),
                        new PaymentApprovedMessage(ORDER_ID, payment.getId(), AMOUNT, NOW));
    }

    @Test
    void aChargePaidAfterTheOrderEndedStillWins() {
        Payment payment = awaitingPix();
        payment.cancel(NOW);
        stored(payment);

        service.receive(webhook("charge.paid"));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        verify(publisher).publish(eq("payment.events"), eq(ORDER_ID.toString()), any(PaymentApprovedMessage.class));
    }

    @Test
    void aCardPaidBeforeItsChargeWasRecordedIsApprovedToo() {
        Payment payment = stored(
                Payment.register(ORDER_ID, CUSTOMER_ID, AMOUNT, PaymentMethod.CARD, NOW.plusSeconds(600), NOW, NOW));

        service.receive(webhook("charge.paid"));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        assertThat(payment.getPspChargeId()).isEqualTo(CHARGE_ID);
    }

    @Test
    void theSameEventTwiceAppliesOnce() {
        given(receipts.markReceived(any(), anyString(), anyString(), any())).willReturn(0);

        service.receive(webhook("charge.paid"));

        verify(payments, never()).findLockedByOrderId(any());
        verifyNoInteractions(publisher);
    }

    @Test
    void aDeclinedCardTellsBookingWhy() {
        Payment payment =
                Payment.register(ORDER_ID, CUSTOMER_ID, AMOUNT, PaymentMethod.CARD, NOW.plusSeconds(600), NOW, NOW);
        payment.recordCharge(new CreatedCharge(CHARGE_ID, null), NOW);
        stored(payment);

        service.receive(webhook("charge.declined"));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.DECLINED);
        verify(publisher)
                .publish(
                        "payment.events",
                        ORDER_ID.toString(),
                        new PaymentDeclinedMessage(ORDER_ID, payment.getId(), "CARD_DECLINED"));
    }

    @Test
    void aRefundedChargeCompletesTheRefundAndTellsBooking() {
        Payment payment = stored(approvedPix());
        Refund refund = Refund.request(payment, "ORDER_EXPIRED", NOW, NOW);
        given(refunds.findLockedByPaymentId(payment.getId())).willReturn(Optional.of(refund));

        service.receive(webhook("charge.refunded"));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.REFUNDED);
        assertThat(refund.getStatus()).isEqualTo(RefundStatus.COMPLETED);
        assertThat(refund.getCompletedAt()).isEqualTo(NOW);
        verify(publisher)
                .publish(
                        "payment.events",
                        ORDER_ID.toString(),
                        new PaymentRefundedMessage(ORDER_ID, payment.getId(), AMOUNT, NOW));
    }

    @Test
    void newsThatDoesNotFitTheStateChangesNothing() {
        Payment payment = stored(approvedPix());

        service.receive(webhook("charge.declined"));
        service.receive(webhook("charge.expired"));
        service.receive(webhook("charge.cancelled"));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        verifyNoInteractions(publisher);
    }

    @Test
    void theBankCancellingOrExpiringAChargeOnlyMovesTheStatus() {
        Payment cancelled = stored(awaitingPix());
        service.receive(webhook("charge.cancelled"));

        assertThat(cancelled.getStatus()).isEqualTo(PaymentStatus.CANCELLED);
        verifyNoInteractions(publisher);
    }

    @Test
    void refusesAForgedWebhookBeforeTouchingAnything() {
        ReceivedWebhook signed = webhook("charge.paid");
        ReceivedWebhook forged = new ReceivedWebhook(
                signed.eventId(),
                signed.timestamp(),
                signed.signature(),
                signed.body().replace("297.00", "1.00"));

        assertThatThrownBy(() -> service.receive(forged)).isInstanceOf(InvalidWebhookException.class);
        verifyNoInteractions(receipts, payments, publisher);
    }

    @Test
    void trustsOnlyTheEventIdInsideTheSignedBody() {
        ReceivedWebhook signed = webhook("charge.paid");
        ReceivedWebhook swapped = new ReceivedWebhook(
                UUID.randomUUID().toString(), signed.timestamp(), signed.signature(), signed.body());

        assertThatThrownBy(() -> service.receive(swapped))
                .isInstanceOf(InvalidWebhookException.class)
                .hasMessage("X-Psp-Event-Id does not match the signed body");
        verifyNoInteractions(receipts);
    }

    @Test
    void acknowledgesAndIgnoresWhatIsNotOurs() {
        given(receipts.markReceived(any(), anyString(), anyString(), any())).willReturn(1);
        UUID eventId = UUID.randomUUID();
        String unknownOrder = webhookBody(eventId, "charge.paid", CHARGE_ID, UUID.randomUUID());
        UUID otherEvent = UUID.randomUUID();
        String unknownType = webhookBody(otherEvent, "charge.disputed", CHARGE_ID, ORDER_ID);
        stored(awaitingPix());

        service.receive(signedWebhook(eventId, unknownOrder, NOW));
        service.receive(signedWebhook(otherEvent, unknownType, NOW));

        verifyNoInteractions(publisher);
    }

    @Test
    void refusesABodyWithoutTheFieldsItNeeds() {
        UUID eventId = UUID.randomUUID();
        String body = """
                {"eventId":"%s","reference":"%s"}""".formatted(eventId, ORDER_ID);

        assertThatThrownBy(() -> service.receive(signedWebhook(eventId, body, NOW)))
                .isInstanceOf(BusinessRuleException.class);
    }

    private ReceivedWebhook webhook(String type) {
        UUID eventId = UUID.randomUUID();
        return signedWebhook(eventId, webhookBody(eventId, type, CHARGE_ID, ORDER_ID), NOW);
    }

    private Payment stored(Payment payment) {
        given(receipts.markReceived(any(), anyString(), anyString(), any())).willReturn(1);
        given(payments.findLockedByOrderId(ORDER_ID)).willReturn(Optional.of(payment));
        return payment;
    }
}
