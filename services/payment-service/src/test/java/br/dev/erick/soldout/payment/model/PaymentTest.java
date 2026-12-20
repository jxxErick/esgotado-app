package br.dev.erick.soldout.payment.model;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.AMOUNT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CHARGE_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CUSTOMER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.EXPIRES_AT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.ORDER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.PIX_CODE;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.approvedPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.awaitingPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.pendingPayment;
import static org.assertj.core.api.Assertions.assertThat;

import java.util.UUID;
import org.junit.jupiter.api.Test;

class PaymentTest {

    @Test
    void startsPendingWithItsIdKnownBeforeSaving() {
        Payment payment = pendingPayment(PaymentMethod.PIX);

        assertThat(payment.getId()).isNotNull();
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.PENDING);
        assertThat(payment.getOrderId()).isEqualTo(ORDER_ID);
        assertThat(payment.getCustomerId()).isEqualTo(CUSTOMER_ID);
        assertThat(payment.getMethod()).isEqualTo(PaymentMethod.PIX);
        assertThat(payment.getCreatedAt()).isEqualTo(NOW);
        assertThat(payment.getUpdatedAt()).isEqualTo(NOW);
        assertThat(payment.getAmount()).isEqualByComparingTo(AMOUNT);
        assertThat(payment.getExpiresAt()).isEqualTo(EXPIRES_AT);
        assertThat(payment.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(30));
        assertThat(payment.awaitsCharge()).isTrue();
        assertThat(payment.isApproved()).isFalse();
        assertThat(payment.isOwnedBy(CUSTOMER_ID)).isTrue();
        assertThat(payment.isOwnedBy(UUID.randomUUID())).isFalse();
    }

    @Test
    void keepsTheTraceOfTheOrderThatAskedForIt() {
        Payment payment = pendingPayment(PaymentMethod.PIX);

        payment.keepTrace("00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-01");

        assertThat(payment.getTraceparent()).isEqualTo("00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-01");
    }

    @Test
    void theChargeMovesItToAwaitingPaymentWithTheCode() {
        Payment payment = pendingPayment(PaymentMethod.PIX);

        boolean wanted = payment.recordCharge(new CreatedCharge(CHARGE_ID, PIX_CODE), NOW.plusSeconds(1));

        assertThat(wanted).isTrue();
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.AWAITING_PAYMENT);
        assertThat(payment.getPspChargeId()).isEqualTo(CHARGE_ID);
        assertThat(payment.getPixCopyPaste()).isEqualTo(PIX_CODE);
        assertThat(payment.getNextAttemptAt()).isNull();
        assertThat(payment.getUpdatedAt()).isEqualTo(NOW.plusSeconds(1));
        assertThat(payment.awaitsCharge()).isFalse();
    }

    @Test
    void theFirstChargeRecordedStays() {
        Payment payment = awaitingPix();

        payment.recordCharge(new CreatedCharge("ch_second", "another code"), NOW.plusSeconds(5));

        assertThat(payment.getPspChargeId()).isEqualTo(CHARGE_ID);
        assertThat(payment.getPixCopyPaste()).isEqualTo(PIX_CODE);
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.AWAITING_PAYMENT);
    }

    @Test
    void aChargeThatArrivesAfterTheOrderEndedIsNotWanted() {
        Payment expired = pendingPayment(PaymentMethod.PIX);
        expired.expire(NOW.plusSeconds(1));
        Payment cancelled = pendingPayment(PaymentMethod.PIX);
        cancelled.cancel(NOW.plusSeconds(1));

        assertThat(expired.recordCharge(new CreatedCharge(CHARGE_ID, PIX_CODE), NOW.plusSeconds(2)))
                .isFalse();
        assertThat(cancelled.recordCharge(new CreatedCharge(CHARGE_ID, PIX_CODE), NOW.plusSeconds(2)))
                .isFalse();
        assertThat(expired.getStatus()).isEqualTo(PaymentStatus.EXPIRED);
        assertThat(cancelled.getStatus()).isEqualTo(PaymentStatus.CANCELLED);
        assertThat(expired.getPspChargeId()).isEqualTo(CHARGE_ID);
    }

    @Test
    void aWebhookThatBeatTheChargeRecordingStays() {
        Payment payment = pendingPayment(PaymentMethod.CARD);
        payment.approve(CHARGE_ID, NOW.plusSeconds(1));
        assertThat(payment.getPspChargeId()).isEqualTo(CHARGE_ID);
        assertThat(payment.isApproved()).isTrue();

        boolean wanted = payment.recordCharge(new CreatedCharge(CHARGE_ID, null), NOW.plusSeconds(2));

        assertThat(wanted).isTrue();
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        assertThat(payment.getApprovedAt()).isEqualTo(NOW.plusSeconds(1));
    }

    @Test
    void anApprovalKeepsTheChargeItAlreadyKnows() {
        Payment payment = awaitingPix();

        assertThat(payment.approve("ch_other", NOW.plusSeconds(30))).isTrue();

        assertThat(payment.getPspChargeId()).isEqualTo(CHARGE_ID);
        assertThat(payment.getApprovedAt()).isEqualTo(NOW.plusSeconds(30));
    }

    @Test
    void theMoneyAlwaysWinsEvenAfterTheOrderEnded() {
        Payment cancelled = awaitingPix();
        Payment expired = awaitingPix();

        assertThat(cancelled.cancel(NOW.plusSeconds(600))).isTrue();
        assertThat(expired.expire(NOW.plusSeconds(600))).isTrue();
        assertThat(cancelled.approve(CHARGE_ID, NOW.plusSeconds(601))).isTrue();
        assertThat(expired.approve(CHARGE_ID, NOW.plusSeconds(601))).isTrue();
        assertThat(cancelled.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        assertThat(expired.getStatus()).isEqualTo(PaymentStatus.APPROVED);
    }

    @Test
    void lateOrRepeatedNewsChangesNothing() {
        Payment approved = approvedPix();

        assertThat(approved.approve(CHARGE_ID, NOW.plusSeconds(120))).isFalse();
        assertThat(approved.decline(NOW.plusSeconds(120))).isFalse();
        assertThat(approved.cancel(NOW.plusSeconds(120))).isFalse();
        assertThat(approved.expire(NOW.plusSeconds(120))).isFalse();
        assertThat(approved.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        assertThat(approved.getApprovedAt()).isEqualTo(NOW.plusSeconds(60));
    }

    @Test
    void onlyAnApprovedPaymentIsRefunded() {
        Payment awaiting = awaitingPix();
        Payment approved = approvedPix();

        assertThat(awaiting.markRefunded(NOW)).isFalse();
        assertThat(approved.markRefunded(NOW.plusSeconds(300))).isTrue();
        assertThat(approved.getStatus()).isEqualTo(PaymentStatus.REFUNDED);
        assertThat(approved.approve(CHARGE_ID, NOW.plusSeconds(301))).isFalse();
    }

    @Test
    void aDeclinedCardIsFinal() {
        Payment payment = pendingPayment(PaymentMethod.CARD);
        payment.recordCharge(new CreatedCharge(CHARGE_ID, null), NOW);

        assertThat(payment.decline(NOW.plusSeconds(1))).isTrue();
        assertThat(payment.approve(CHARGE_ID, NOW.plusSeconds(2))).isFalse();
        assertThat(payment.cancel(NOW.plusSeconds(2))).isFalse();
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.DECLINED);
    }

    @Test
    void failuresCountAndEndingUnpaidStopsTheRetries() {
        Payment payment = pendingPayment(PaymentMethod.PIX);

        payment.chargeFailed(NOW.plusSeconds(1), NOW.plusSeconds(3));

        assertThat(payment.getAttempts()).isEqualTo(1);
        assertThat(payment.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(3));
        assertThat(payment.cancel(NOW.plusSeconds(2))).isTrue();
        assertThat(payment.getNextAttemptAt()).isNull();
        assertThat(payment.awaitsCharge()).isFalse();
    }

    @Test
    void isPastDueFromItsDeadlineOn() {
        Payment payment = pendingPayment(PaymentMethod.PIX);

        assertThat(payment.isPastDueAt(EXPIRES_AT.minusMillis(1))).isFalse();
        assertThat(payment.isPastDueAt(EXPIRES_AT)).isTrue();
    }
}
