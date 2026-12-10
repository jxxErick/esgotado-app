package br.dev.erick.soldout.catalog.dto;

import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** A card of the showcase: what, where, when and from how much. */
public record ShowcaseEventResponse(
        UUID id,
        String title,
        EventCategory category,
        Instant startsAt,
        String venueName,
        String city,
        BigDecimal priceFrom,
        boolean waitingRoomEnabled) {

    public static ShowcaseEventResponse from(Event event) {
        return new ShowcaseEventResponse(
                event.getId(),
                event.getTitle(),
                event.getCategory(),
                event.getStartsAt(),
                event.getVenue().getName(),
                event.getVenue().getCity(),
                event.lowestPrice().orElse(null),
                event.getWaitingRoom().enabled());
    }
}
