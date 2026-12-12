package br.dev.erick.soldout.booking.service.lock;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.HOLD_DURATION;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.exception.SeatUnavailableException;
import br.dev.erick.soldout.booking.model.SeatClaim;
import br.dev.erick.soldout.booking.repository.SeatLockRepository;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.RedisConnectionFailureException;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionSynchronizationUtils;

/** What only the Redis turnstile does; what both locks do is in SeatLockStrategyContract. */
class RedisSeatLockStrategyTest {

    private static final UUID HOLD_ID = UUID.randomUUID();
    private static final SeatClaim CLAIM = new SeatClaim(EVENT_ID, HOLD_ID, List.of(A1, A2), NOW.plus(HOLD_DURATION));

    private final SeatLockStrategy database = mock(SeatLockStrategy.class);
    private final SeatLockRepository seatLocks = mock(SeatLockRepository.class);
    private final RedisSeatLockStrategy strategy = new RedisSeatLockStrategy(database, seatLocks, CLOCK);

    @BeforeEach
    void startTransaction() {
        TransactionSynchronizationManager.initSynchronization();
    }

    @AfterEach
    void endTransaction() {
        TransactionSynchronizationManager.clearSynchronization();
    }

    @Test
    void locksForAsLongAsTheHoldLasts() {
        when(seatLocks.lockAll(EVENT_ID, List.of(A1, A2), HOLD_ID, HOLD_DURATION))
                .thenReturn(true);

        strategy.hold(CLAIM);

        verify(database).hold(CLAIM);
    }

    @Test
    void turnsAwayWhatRedisRefusesWithoutTouchingTheDatabase() {
        when(seatLocks.lockAll(any(), any(), any(), any())).thenReturn(false);

        assertThatThrownBy(() -> strategy.hold(CLAIM)).isInstanceOf(SeatUnavailableException.class);

        verify(database, never()).hold(any());
    }

    @Test
    void givesTheRedisLocksBackWhenTheDatabaseSaysNo() {
        when(seatLocks.lockAll(any(), any(), any(), any())).thenReturn(true);
        doThrow(new SeatUnavailableException()).when(database).hold(CLAIM);

        assertThatThrownBy(() -> strategy.hold(CLAIM)).isInstanceOf(SeatUnavailableException.class);
        TransactionSynchronizationUtils.triggerAfterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK);

        verify(seatLocks).unlock(EVENT_ID, List.of(A1, A2), HOLD_ID);
    }

    @Test
    void keepsTheRedisLocksOfACommittedHold() {
        when(seatLocks.lockAll(any(), any(), any(), any())).thenReturn(true);

        strategy.hold(CLAIM);
        TransactionSynchronizationUtils.triggerAfterCompletion(TransactionSynchronization.STATUS_COMMITTED);

        verify(seatLocks, never()).unlock(any(), any(), any());
    }

    @Test
    void holdsWithTheDatabaseAloneWhenRedisIsDown() {
        when(seatLocks.lockAll(any(), any(), any(), any()))
                .thenThrow(new RedisConnectionFailureException("Connection refused"));

        strategy.hold(CLAIM);

        verify(database).hold(CLAIM);
    }

    @Test
    void unlocksReleasedSeatsOnlyOnceTheReleaseCommits() {
        when(database.release(EVENT_ID, HOLD_ID)).thenReturn(List.of(A1, A2));

        strategy.release(EVENT_ID, HOLD_ID);
        verify(seatLocks, never()).unlock(any(), any(), any());
        TransactionSynchronizationUtils.triggerAfterCompletion(TransactionSynchronization.STATUS_COMMITTED);

        verify(seatLocks).unlock(EVENT_ID, List.of(A1, A2), HOLD_ID);
    }
}
