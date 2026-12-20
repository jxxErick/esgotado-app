package br.dev.erick.soldout.booking.model;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.HOLD_DURATION;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.OTHER_CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.booking.exception.ConflictException;
import java.time.Instant;
import org.junit.jupiter.api.Test;

class HoldTest {

    @Test
    void startsActiveUntilItsDeadline() {
        Hold hold = activeHold(CUSTOMER);

        assertThat(hold.isActive()).isTrue();
        assertThat(hold.getStatus()).isEqualTo(HoldStatus.ACTIVE);
        assertThat(hold.getEventId()).isEqualTo(EVENT_ID);
        assertThat(hold.getCustomerId()).isEqualTo(CUSTOMER);
        assertThat(hold.getIdempotencyKey()).isEqualTo("key-1");
        assertThat(hold.getExpiresAt()).isEqualTo(NOW.plus(HOLD_DURATION));
        assertThat(hold.getCreatedAt()).isEqualTo(NOW);
        assertThat(hold.getEndedAt()).isNull();
    }

    @Test
    void isExpiredFromItsDeadlineOn() {
        Hold hold = activeHold(CUSTOMER);
        Instant deadline = hold.getExpiresAt();

        assertThat(hold.isExpiredAt(deadline.minusNanos(1))).isFalse();
        assertThat(hold.isExpiredAt(deadline)).isTrue();
    }

    @Test
    void releasingEndsIt() {
        Hold hold = activeHold(CUSTOMER);

        hold.release(NOW.plusSeconds(30));

        assertThat(hold.getStatus()).isEqualTo(HoldStatus.RELEASED);
        assertThat(hold.getEndedAt()).isEqualTo(NOW.plusSeconds(30));
        assertThat(hold.isActive()).isFalse();
    }

    @Test
    void expiringEndsIt() {
        Hold hold = activeHold(CUSTOMER);

        hold.expire(hold.getExpiresAt());

        assertThat(hold.getStatus()).isEqualTo(HoldStatus.EXPIRED);
        assertThat(hold.getEndedAt()).isEqualTo(hold.getExpiresAt());
    }

    @Test
    void anEndedHoldDoesNotEndAgain() {
        Hold hold = activeHold(CUSTOMER);
        hold.expire(hold.getExpiresAt());

        assertThatThrownBy(() -> hold.release(NOW))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Essa reserva já foi encerrada.");
        assertThat(hold.getStatus()).isEqualTo(HoldStatus.EXPIRED);
    }

    @Test
    void belongsOnlyToItsCustomer() {
        Hold hold = activeHold(CUSTOMER);

        assertThat(hold.isOwnedBy(CUSTOMER)).isTrue();
        assertThat(hold.isOwnedBy(OTHER_CUSTOMER)).isFalse();
    }
}
