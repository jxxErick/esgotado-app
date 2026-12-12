package br.dev.erick.soldout.booking.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * What booking reads from the catalog's EventPublished (docs/02-design.md §4). Booking keeps its own copy of the
 * contract and reads only the fields it uses; the rest of the JSON is ignored.
 */
public record EventPublishedMessage(
        UUID eventId,
        UUID organizerId,
        String title,
        String venueName,
        String city,
        Instant startsAt,
        int maxSeatsPerOrder,
        WaitingRoom waitingRoom,
        List<PublishedSector> sectors) {

    public static final String TOPIC = "catalog.events";
    public static final String TYPE = "EventPublished";

    public EventPublishedMessage {
        sectors = List.copyOf(sectors);
    }

    public int seatCount() {
        return sectors.stream().mapToInt(sector -> sector.seats().size()).sum();
    }

    public record WaitingRoom(boolean enabled, int batchSize, int intervalSeconds) {}

    public record PublishedSector(UUID sectorId, String name, BigDecimal price, List<PublishedSeat> seats) {

        public PublishedSector {
            seats = List.copyOf(seats);
        }
    }

    public record PublishedSeat(UUID seatId, String row, int number) {}
}
