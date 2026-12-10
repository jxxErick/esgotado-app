package br.dev.erick.soldout.catalog.dto;

import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.model.EventStatus;
import br.dev.erick.soldout.catalog.model.Venue;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** The event as its organizer sees it, drafts included. */
public record OrganizerEventResponse(
        UUID id,
        String title,
        String description,
        EventCategory category,
        Instant startsAt,
        EventStatus status,
        UUID venueId,
        String venueName,
        String city,
        int maxSeatsPerOrder,
        WaitingRoomSettings waitingRoom,
        List<SectorPriceResponse> prices,
        Instant publishedAt) {

    public static OrganizerEventResponse from(Event event) {
        Venue venue = event.getVenue();
        List<SectorPriceResponse> prices = venue.getSectors().stream()
                .map(sector -> new SectorPriceResponse(
                        sector.getId(),
                        sector.getName(),
                        sector.seatCount(),
                        event.priceOf(sector).orElse(null)))
                .toList();
        return new OrganizerEventResponse(
                event.getId(),
                event.getTitle(),
                event.getDescription(),
                event.getCategory(),
                event.getStartsAt(),
                event.getStatus(),
                venue.getId(),
                venue.getName(),
                venue.getCity(),
                event.getMaxSeatsPerOrder(),
                WaitingRoomSettings.from(event.getWaitingRoom()),
                prices,
                event.getPublishedAt());
    }
}
