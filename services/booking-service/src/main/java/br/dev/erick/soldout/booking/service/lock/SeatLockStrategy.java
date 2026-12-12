package br.dev.erick.soldout.booking.service.lock;

import br.dev.erick.soldout.booking.model.SeatClaim;
import java.util.List;
import java.util.UUID;

/**
 * Keeps one seat from going to two buyers, even with several booking instances (RF11). Both implementations pass the
 * same contract test, and soldout.booking.seat-lock picks one (docs/02-design.md §5). Both run inside the caller's
 * transaction: nothing they do sticks unless it commits.
 */
public interface SeatLockStrategy {

    /** Holds every seat of the claim, or none: throws SeatUnavailableException when any is taken. */
    void hold(SeatClaim claim);

    /** Frees the seats the hold still holds and returns their ids. */
    List<UUID> release(UUID eventId, UUID holdId);

    /** Sells the seats the hold still holds, once its order is paid, and returns their ids. */
    List<UUID> sell(UUID eventId, UUID holdId);
}
