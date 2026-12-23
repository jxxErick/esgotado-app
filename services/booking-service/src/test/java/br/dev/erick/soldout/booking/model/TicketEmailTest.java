package br.dev.erick.soldout.booking.model;

import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;

import java.util.UUID;
import org.junit.jupiter.api.Test;

class TicketEmailTest {

    private static final UUID ORDER_ID = UUID.randomUUID();

    private final TicketEmail email = TicketEmail.queue(ORDER_ID, "00-trace-span-01", NOW);

    @Test
    void startsInLineAndDueAtOnce() {
        assertThat(email.getOrderId()).isEqualTo(ORDER_ID);
        assertThat(email.getStatus()).isEqualTo(TicketEmailStatus.QUEUED);
        assertThat(email.getAttempts()).isZero();
        assertThat(email.getNextAttemptAt()).isEqualTo(NOW);
        assertThat(email.getTraceparent()).isEqualTo("00-trace-span-01");
        assertThat(email.getCreatedAt()).isEqualTo(NOW);
        assertThat(email.getSentAt()).isNull();
    }

    @Test
    void aClaimOnlyPutsItOff() {
        email.claimUntil(NOW.plusSeconds(300));

        assertThat(email.getStatus()).isEqualTo(TicketEmailStatus.QUEUED);
        assertThat(email.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(300));
        assertThat(email.getAttempts()).isZero();
    }

    @Test
    void onceSentThereIsNothingLeftToDo() {
        email.markSent(NOW.plusSeconds(2));

        assertThat(email.getStatus()).isEqualTo(TicketEmailStatus.SENT);
        assertThat(email.getSentAt()).isEqualTo(NOW.plusSeconds(2));
        assertThat(email.getNextAttemptAt()).isNull();
    }

    @Test
    void aFailureCountsAndWaitsForAnotherAttempt() {
        email.sendFailed(NOW.plusSeconds(30));
        email.sendFailed(NOW.plusSeconds(90));

        assertThat(email.getStatus()).isEqualTo(TicketEmailStatus.QUEUED);
        assertThat(email.getAttempts()).isEqualTo(2);
        assertThat(email.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(90));
    }

    @Test
    void givingUpCountsTheLastFailureAndEndsIt() {
        email.sendFailed(NOW.plusSeconds(30));

        email.giveUp();

        assertThat(email.getStatus()).isEqualTo(TicketEmailStatus.GAVE_UP);
        assertThat(email.getAttempts()).isEqualTo(2);
        assertThat(email.getNextAttemptAt()).isNull();
        assertThat(email.getSentAt()).isNull();
    }
}
