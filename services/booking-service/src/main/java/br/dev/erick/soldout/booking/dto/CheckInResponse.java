package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.CheckInResult;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.model.TicketType;
import java.time.Instant;
import java.util.UUID;

/**
 * The gate's answer (RF22). VALID lets the ticket in now; ALREADY_USED says when and through which gate it went in;
 * INVALID says why in {@code reason}. A ticket of this event brings its seat, and one of another event brings that
 * event, so the gate can tell the person where to go.
 */
public record CheckInResponse(
        CheckInResult result,
        String reason,
        UUID ticketId,
        UUID eventId,
        String eventTitle,
        Instant startsAt,
        String sectorName,
        String row,
        Integer number,
        TicketType ticketType,
        Instant checkedInAt,
        String checkedInGate) {

    public static CheckInResponse valid(Ticket ticket, EventSale sale, Instant now, String gate) {
        return ofTicket(CheckInResult.VALID, ticket, sale, now, gate);
    }

    /** {@code ticket} as the winning read left it. */
    public static CheckInResponse alreadyUsed(Ticket ticket, EventSale sale) {
        return ofTicket(CheckInResult.ALREADY_USED, ticket, sale, ticket.getCheckedInAt(), ticket.getCheckedInGate());
    }

    public static CheckInResponse ofAnotherEvent(UUID ticketId, EventSale other, String reason) {
        return new CheckInResponse(
                CheckInResult.INVALID,
                reason,
                ticketId,
                other.getId(),
                other.getTitle(),
                other.getStartsAt(),
                null,
                null,
                null,
                null,
                null,
                null);
    }

    public static CheckInResponse invalid(String reason) {
        return new CheckInResponse(
                CheckInResult.INVALID, reason, null, null, null, null, null, null, null, null, null, null);
    }

    private static CheckInResponse ofTicket(
            CheckInResult result, Ticket ticket, EventSale sale, Instant checkedInAt, String gate) {
        return new CheckInResponse(
                result,
                null,
                ticket.getId(),
                sale.getId(),
                sale.getTitle(),
                sale.getStartsAt(),
                ticket.getSectorName(),
                ticket.getRowLabel(),
                ticket.getNumber(),
                ticket.getTicketType(),
                checkedInAt,
                gate);
    }
}
