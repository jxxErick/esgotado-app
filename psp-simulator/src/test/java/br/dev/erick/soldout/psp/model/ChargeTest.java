package br.dev.erick.soldout.psp.model;

import static br.dev.erick.soldout.psp.PspFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.psp.exception.ChargeAlreadyPaidException;
import br.dev.erick.soldout.psp.exception.ConflictException;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class ChargeTest {

    private static final Instant DUE = NOW.plus(Duration.ofMinutes(15));
    private static final BigDecimal AMOUNT = new BigDecimal("396.00");

    private static Charge pix() {
        return Charge.pix(UUID.randomUUID(), "order-1", AMOUNT, new PixCopyPaste("000201"), NOW, DUE);
    }

    private static Charge card() {
        return Charge.card(UUID.randomUUID(), "order-1", AMOUNT, NOW);
    }

    @Test
    void paysAnOpenPixCharge() {
        Charge charge = pix();

        charge.pay(NOW.plusSeconds(30));

        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.PAID);
        assertThat(charge.getPaidAt()).isEqualTo(NOW.plusSeconds(30));
    }

    @Test
    void refusesToPayTwice() {
        Charge charge = pix();
        charge.pay(NOW);

        assertThatThrownBy(() -> charge.pay(NOW)).isInstanceOf(ChargeAlreadyPaidException.class);
    }

    @Test
    void refusesToPayAtTheDueTimeEvenBeforeTheJobClosesIt() {
        Charge charge = pix();

        assertThatThrownBy(() -> charge.pay(DUE))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Essa cobrança venceu.");
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.PENDING);
    }

    @Test
    void refusesToPayACancelledCharge() {
        Charge charge = pix();
        charge.cancel(NOW);

        assertThatThrownBy(() -> charge.pay(NOW)).hasMessage("Essa cobrança foi cancelada.");
    }

    @Test
    void aCardChargeIsNotPaidInTheApp() {
        Charge charge = card();

        assertThatThrownBy(() -> charge.pay(NOW)).isInstanceOf(ConflictException.class);
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.PENDING);
    }

    @Test
    void expiresOnceAndOnlyFromTheDueTime() {
        Charge charge = pix();

        assertThat(charge.expire(DUE.minusSeconds(1))).isFalse();
        assertThat(charge.expire(DUE)).isTrue();
        assertThat(charge.expire(DUE.plusSeconds(1))).isFalse();
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.EXPIRED);
        assertThat(charge.getEndedAt()).isEqualTo(DUE);
    }

    @Test
    void aCardChargeNeverExpires() {
        assertThat(card().expire(NOW.plus(Duration.ofDays(1)))).isFalse();
    }

    @Test
    void cancelsAnOpenChargeOnce() {
        Charge charge = pix();

        assertThat(charge.cancel(NOW)).isTrue();
        assertThat(charge.cancel(NOW)).isFalse();
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.CANCELLED);
    }

    @Test
    void cancellingAnExpiredChargeChangesNothing() {
        Charge charge = pix();
        charge.expire(DUE);

        assertThat(charge.cancel(DUE)).isFalse();
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.EXPIRED);
    }

    @Test
    void aPaidChargeCannotBeCancelled() {
        Charge charge = pix();
        charge.pay(NOW);

        assertThatThrownBy(() -> charge.cancel(NOW)).isInstanceOf(ChargeAlreadyPaidException.class);
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.PAID);
    }

    @Test
    void refundsAPaidChargeOncePerIdempotencyKey() {
        Charge charge = pix();
        charge.pay(NOW);
        UUID refundId = UUID.randomUUID();

        assertThat(charge.refund("refund-1", refundId, NOW)).isTrue();
        assertThat(charge.refund("refund-1", UUID.randomUUID(), NOW)).isFalse();

        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.REFUNDED);
        assertThat(charge.getRefund().id()).isEqualTo(refundId);
        assertThat(charge.getRefund().amount()).isEqualByComparingTo(AMOUNT);
        assertThatThrownBy(() -> charge.refund("refund-2", UUID.randomUUID(), NOW))
                .hasMessage("Essa cobrança já foi estornada.");
    }

    @Test
    void onlyAPaidChargeCanBeRefunded() {
        Charge charge = pix();

        assertThatThrownBy(() -> charge.refund("refund-1", UUID.randomUUID(), NOW))
                .hasMessage("Só dá para estornar uma cobrança paga.");
    }

    @Test
    void theBankAnswersACardChargeOnce() {
        Charge charge = card();

        assertThat(charge.approve(NOW)).isTrue();
        assertThat(charge.decline(NOW)).isFalse();
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.PAID);
    }

    @Test
    void aCancelledCardChargeIsNotAnswered() {
        Charge charge = card();
        charge.cancel(NOW);

        assertThat(charge.approve(NOW)).isFalse();
        assertThat(charge.decline(NOW)).isFalse();
        assertThat(charge.getStatus()).isEqualTo(ChargeStatus.CANCELLED);
    }

    @Test
    void theBankOnlyAnswersCardCharges() {
        Charge charge = pix();

        assertThat(charge.approve(NOW)).isFalse();
        assertThat(charge.decline(NOW)).isFalse();
    }
}
