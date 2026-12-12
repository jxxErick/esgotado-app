package br.dev.erick.soldout.booking.service.lock;

import br.dev.erick.soldout.booking.exception.SeatUnavailableException;
import br.dev.erick.soldout.booking.model.SeatClaim;
import br.dev.erick.soldout.booking.repository.SeatLockRepository;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * A fast turnstile in front of the database (docs/02-design.md §5). Redis turns contenders away in microseconds,
 * without taking a database connection, and only who gets through reaches the same conditional UPDATE, which stays
 * the source of truth. So Redis can lose a lock, or be down, and a seat still never goes to two buyers.
 */
public class RedisSeatLockStrategy implements SeatLockStrategy {

    private static final Logger log = LoggerFactory.getLogger(RedisSeatLockStrategy.class);

    private final SeatLockStrategy database;
    private final SeatLockRepository seatLocks;
    private final Clock clock;
    private final AtomicBoolean redisDown = new AtomicBoolean();

    public RedisSeatLockStrategy(SeatLockStrategy database, SeatLockRepository seatLocks, Clock clock) {
        this.database = database;
        this.seatLocks = seatLocks;
        this.clock = clock;
    }

    @Override
    public void hold(SeatClaim claim) {
        if (lockInRedis(claim)) {
            // The Redis locks are this claim's now: if the transaction does not commit, they go back at once
            whenTransactionEnds(committed -> {
                if (!committed) {
                    unlockQuietly(claim.eventId(), claim.seatIds(), claim.holdId());
                }
            });
        }
        database.hold(claim);
    }

    @Override
    public List<UUID> release(UUID eventId, UUID holdId) {
        List<UUID> seatIds = database.release(eventId, holdId);
        whenTransactionEnds(committed -> {
            if (committed) {
                unlockQuietly(eventId, seatIds, holdId);
            }
        });
        return seatIds;
    }

    /** A sold seat is out of the race for good: the database says SOLD, so the Redis locks can go. */
    @Override
    public List<UUID> sell(UUID eventId, UUID holdId) {
        List<UUID> seatIds = database.sell(eventId, holdId);
        whenTransactionEnds(committed -> {
            if (committed) {
                unlockQuietly(eventId, seatIds, holdId);
            }
        });
        return seatIds;
    }

    /** @return true when this claim now owns the Redis locks; false when Redis is down and the database decides alone */
    private boolean lockInRedis(SeatClaim claim) {
        boolean locked;
        try {
            Duration ttl = Duration.between(clock.instant(), claim.until());
            locked = seatLocks.lockAll(claim.eventId(), claim.seatIds(), claim.holdId(), ttl);
        } catch (DataAccessException redisError) {
            if (redisDown.compareAndSet(false, true)) {
                log.warn("Redis is unreachable; holding seats with the database alone", redisError);
            }
            return false;
        }
        if (redisDown.compareAndSet(true, false)) {
            log.info("Redis is back; seat locks go through it again");
        }
        if (!locked) {
            throw new SeatUnavailableException();
        }
        return true;
    }

    private void unlockQuietly(UUID eventId, List<UUID> seatIds, UUID holdId) {
        try {
            seatLocks.unlock(eventId, seatIds, holdId);
        } catch (DataAccessException redisError) {
            log.warn(
                    "Could not unlock {} seats of hold {} in Redis; the locks expire on their own",
                    seatIds.size(),
                    holdId);
        }
    }

    private static void whenTransactionEnds(CompletionAction action) {
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCompletion(int status) {
                action.run(status == STATUS_COMMITTED);
            }
        });
    }

    @FunctionalInterface
    private interface CompletionAction {
        void run(boolean committed);
    }
}
