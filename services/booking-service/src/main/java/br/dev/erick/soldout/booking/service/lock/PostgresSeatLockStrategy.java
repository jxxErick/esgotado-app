package br.dev.erick.soldout.booking.service.lock;

import br.dev.erick.soldout.booking.exception.SeatUnavailableException;
import br.dev.erick.soldout.booking.model.SeatClaim;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import java.time.Clock;
import java.util.List;
import java.util.UUID;

/** The conditional UPDATE alone: the database row locks decide who wins, and the database is always the source of truth. */
public class PostgresSeatLockStrategy implements SeatLockStrategy {

    private final EventSeatRepository seats;
    private final Clock clock;

    public PostgresSeatLockStrategy(EventSeatRepository seats, Clock clock) {
        this.seats = seats;
        this.clock = clock;
    }

    @Override
    public void hold(SeatClaim claim) {
        int held = seats.holdAvailable(claim.eventId(), claim.seatIds(), claim.holdId(), clock.instant());
        if (held < claim.seatIds().size()) {
            // The caller's transaction rolls back, and with it the seats this claim did get
            throw new SeatUnavailableException();
        }
    }

    @Override
    public List<UUID> release(UUID eventId, UUID holdId) {
        List<UUID> seatIds = seats.findHeldSeatIds(holdId);
        seats.releaseHeld(holdId, clock.instant());
        return seatIds;
    }

    @Override
    public List<UUID> sell(UUID eventId, UUID holdId) {
        List<UUID> seatIds = seats.findHeldSeatIds(holdId);
        seats.sellHeld(holdId, clock.instant());
        return seatIds;
    }
}
