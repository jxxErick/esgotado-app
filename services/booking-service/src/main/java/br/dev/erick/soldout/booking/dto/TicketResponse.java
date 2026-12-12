package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.model.TicketStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import java.time.Instant;
import java.util.UUID;

/** "Meus ingressos": the event, the seat and the code the screen draws as a QR (RF21). */
public record TicketResponse(
        UUID ticketId,
        UUID orderId,
        UUID eventId,
        String eventTitle,
        String venueName,
        String city,
        Instant startsAt,
        String sectorName,
        String row,
        int number,
        TicketType ticketType,
        String code,
        TicketStatus status,
        Instant checkedInAt) {

    public static TicketResponse of(Ticket ticket, EventSale sale) {
        return new TicketResponse(
                ticket.getId(),
                ticket.getOrderId(),
                ticket.getEventId(),
                sale.getTitle(),
                sale.getVenueName(),
                sale.getCity(),
                sale.getStartsAt(),
                ticket.getSectorName(),
                ticket.getRowLabel(),
                ticket.getNumber(),
                ticket.getTicketType(),
                ticket.getCode(),
                ticket.getStatus(),
                ticket.getCheckedInAt());
    }
}
