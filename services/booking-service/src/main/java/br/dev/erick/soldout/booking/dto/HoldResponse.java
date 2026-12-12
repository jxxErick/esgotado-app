package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.HoldStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** A hold and the seats it still keeps; after it ends the list is empty. */
public record HoldResponse(
        UUID holdId, UUID eventId, HoldStatus status, Instant expiresAt, List<HeldSeat> seats, BigDecimal total) {

    public static HoldResponse of(Hold hold, List<EventSeat> seats) {
        List<HeldSeat> heldSeats = seats.stream().map(HeldSeat::of).toList();
        BigDecimal total = heldSeats.stream().map(HeldSeat::price).reduce(BigDecimal.ZERO, BigDecimal::add);
        return new HoldResponse(
                hold.getId(), hold.getEventId(), hold.getStatus(), hold.getExpiresAt(), heldSeats, total);
    }

    public record HeldSeat(UUID seatId, String sectorName, String row, int number, BigDecimal price) {

        static HeldSeat of(EventSeat seat) {
            return new HeldSeat(
                    seat.getSeatId(), seat.getSectorName(), seat.getRowLabel(), seat.getNumber(), seat.getPrice());
        }
    }
}
