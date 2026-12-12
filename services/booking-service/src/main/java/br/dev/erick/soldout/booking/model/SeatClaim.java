package br.dev.erick.soldout.booking.model;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Which seats of an event a hold wants, and until when. What the seat locks work on. */
public record SeatClaim(UUID eventId, UUID holdId, List<UUID> seatIds, Instant until) {

    public SeatClaim {
        seatIds = List.copyOf(seatIds);
    }
}
