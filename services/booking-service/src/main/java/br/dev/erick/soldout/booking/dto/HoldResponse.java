package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.HoldStatus;
import br.dev.erick.soldout.booking.model.PriceBreakdown;
import br.dev.erick.soldout.booking.model.TicketType;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.function.Function;

/** A hold and the seats it still keeps; after it ends the list is empty. */
public record HoldResponse(
        UUID holdId, UUID eventId, HoldStatus status, Instant expiresAt, List<HeldSeat> seats, BigDecimal total) {

    /** {@code options} prices each seat as every ticket type, so the checkout shows prices without computing any. */
    public static HoldResponse of(Hold hold, List<EventSeat> seats, Function<EventSeat, List<TicketOption>> options) {
        List<HeldSeat> heldSeats = seats.stream()
                .map(seat -> HeldSeat.of(seat, options.apply(seat)))
                .toList();
        BigDecimal total = heldSeats.stream().map(HeldSeat::price).reduce(BigDecimal.ZERO, BigDecimal::add);
        return new HoldResponse(
                hold.getId(), hold.getEventId(), hold.getStatus(), hold.getExpiresAt(), heldSeats, total);
    }

    public record HeldSeat(
            UUID seatId, String sectorName, String row, int number, BigDecimal price, List<TicketOption> options) {

        public HeldSeat {
            options = List.copyOf(options);
        }

        static HeldSeat of(EventSeat seat, List<TicketOption> options) {
            return new HeldSeat(
                    seat.getSeatId(),
                    seat.getSectorName(),
                    seat.getRowLabel(),
                    seat.getNumber(),
                    seat.getPrice(),
                    options);
        }
    }

    /** What the seat costs as one ticket type, from the same price rules the order uses (RF12). */
    public record TicketOption(TicketType type, BigDecimal unitPrice, BigDecimal serviceFee, BigDecimal total) {

        public static TicketOption of(TicketType type, PriceBreakdown price) {
            return new TicketOption(type, price.unitPrice(), price.serviceFee(), price.total());
        }
    }
}
