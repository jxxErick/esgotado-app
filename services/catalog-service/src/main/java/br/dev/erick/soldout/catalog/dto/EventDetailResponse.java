package br.dev.erick.soldout.catalog.dto;

import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.model.Venue;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** The public page of a published event: venue, sectors with prices, date and the purchase limits (RF05). */
public record EventDetailResponse(
        UUID id,
        String title,
        String description,
        EventCategory category,
        Instant startsAt,
        String venueName,
        String city,
        String address,
        int maxSeatsPerOrder,
        boolean waitingRoomEnabled,
        List<SectorDetail> sectors) {

    public record SectorDetail(UUID id, String name, int rowCount, int seatsPerRow, BigDecimal price) {}

    public static EventDetailResponse from(Event event) {
        Venue venue = event.getVenue();
        List<SectorDetail> sectors = venue.getSectors().stream()
                .map(sector -> new SectorDetail(
                        sector.getId(),
                        sector.getName(),
                        sector.getRowCount(),
                        sector.getSeatsPerRow(),
                        event.priceOf(sector).orElse(null)))
                .toList();
        return new EventDetailResponse(
                event.getId(),
                event.getTitle(),
                event.getDescription(),
                event.getCategory(),
                event.getStartsAt(),
                venue.getName(),
                venue.getCity(),
                venue.getAddress(),
                event.getMaxSeatsPerOrder(),
                event.getWaitingRoom().enabled(),
                sectors);
    }
}
