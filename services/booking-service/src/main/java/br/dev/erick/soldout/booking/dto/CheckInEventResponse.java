package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.EventSale;
import java.time.Instant;
import java.util.UUID;

/** A show the gate can work, for the gate to pick before reading QRs. */
public record CheckInEventResponse(UUID eventId, String title, String venueName, String city, Instant startsAt) {

    public static CheckInEventResponse of(EventSale sale) {
        return new CheckInEventResponse(
                sale.getId(), sale.getTitle(), sale.getVenueName(), sale.getCity(), sale.getStartsAt());
    }
}
