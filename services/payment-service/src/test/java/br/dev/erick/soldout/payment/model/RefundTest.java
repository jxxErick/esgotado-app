package br.dev.erick.soldout.payment.model;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.AMOUNT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CHARGE_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.approvedPix;
import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class RefundTest {

    private final Payment payment = approvedPix();

    @Test
    void startsRequestedForTheWholePaymentWithItsIdKnownBeforeSaving() {
        Refund refund = Refund.request(payment, "ORDER_EXPIRED", NOW, NOW.plusSeconds(30));

        assertThat(refund.getId()).isNotNull();
        assertThat(refund.getPaymentId()).isEqualTo(payment.getId());
        assertThat(refund.getAmount()).isEqualByComparingTo(AMOUNT);
        assertThat(refund.getReason()).isEqualTo("ORDER_EXPIRED");
        assertThat(refund.getStatus()).isEqualTo(RefundStatus.REQUESTED);
        assertThat(refund.getCreatedAt()).isEqualTo(NOW);
        assertThat(refund.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(30));
        assertThat(refund.getAttempts()).isZero();
        assertThat(refund.getCompletedAt()).isNull();
        assertThat(refund.awaitsSending()).isTrue();
    }

    @Test
    void asksTheBankWithItsOwnIdAsTheIdempotencyKey() {
        Refund refund = Refund.request(payment, "ORDER_EXPIRED", NOW, NOW);

        assertThat(refund.refundOrder(CHARGE_ID)).isEqualTo(new RefundOrder(refund.getId(), CHARGE_ID));
    }

    @Test
    void failuresCountAndTheJobClaimsTheNextAttempt() {
        Refund refund = Refund.request(payment, "ORDER_CANCELLED", NOW, NOW);

        refund.sendFailed(NOW.plusSeconds(2));
        refund.sendFailed(NOW.plusSeconds(6));
        assertThat(refund.getAttempts()).isEqualTo(2);
        assertThat(refund.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(6));

        refund.claimUntil(NOW.plusSeconds(20));
        assertThat(refund.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(20));
        assertThat(refund.awaitsSending()).isTrue();
    }

    @Test
    void oneTheBankTookWaitsOnlyForTheWebhook() {
        Refund refund = Refund.request(payment, "ORDER_EXPIRED", NOW, NOW);

        refund.recordSent(new RefundReceipt("rf_1"));

        assertThat(refund.getPspRefundId()).isEqualTo("rf_1");
        assertThat(refund.getNextAttemptAt()).isNull();
        assertThat(refund.getStatus()).isEqualTo(RefundStatus.REQUESTED);
        assertThat(refund.awaitsSending()).isFalse();
    }

    @Test
    void theWebhookCompletesIt() {
        Refund refund = Refund.request(payment, "ORDER_EXPIRED", NOW, NOW);
        refund.recordSent(new RefundReceipt("rf_1"));

        refund.complete(NOW.plusSeconds(40));

        assertThat(refund.getStatus()).isEqualTo(RefundStatus.COMPLETED);
        assertThat(refund.getCompletedAt()).isEqualTo(NOW.plusSeconds(40));
    }

    @Test
    void aWebhookThatBeatTheReceiptEndsTheRetries() {
        Refund refund = Refund.request(payment, "ORDER_EXPIRED", NOW, NOW.plusSeconds(30));

        refund.complete(NOW.plusSeconds(5));

        assertThat(refund.getStatus()).isEqualTo(RefundStatus.COMPLETED);
        assertThat(refund.getNextAttemptAt()).isNull();
        assertThat(refund.awaitsSending()).isFalse();
    }
}
