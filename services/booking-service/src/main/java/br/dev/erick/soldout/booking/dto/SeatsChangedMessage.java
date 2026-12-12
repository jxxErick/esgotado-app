package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.SeatStatus;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

/**
 * Seats of an event that changed status. Booking sends it to itself on seat.status, so every instance can tell the
 * browsers watching that map (docs/02-design.md §4). It is also what the live map stream sends.
 */
public record SeatsChangedMessage(UUID eventId, List<ChangedSeat> seats) {

    public static final String TOPIC = "seat.status";
    public static final String TYPE = "SeatsChanged";

    public SeatsChangedMessage {
        seats = List.copyOf(seats);
    }

    public static SeatsChangedMessage of(UUID eventId, Collection<UUID> seatIds, SeatStatus status) {
        return new SeatsChangedMessage(
                eventId,
                seatIds.stream().map(seatId -> new ChangedSeat(seatId, status)).toList());
    }

    public record ChangedSeat(UUID seatId, SeatStatus status) {}
}
