package br.dev.erick.soldout.catalog.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Sales are open: everything the booking service needs to sell the event, seat by seat (docs/02-design.md §4). Seats
 * come grouped by sector so a 5,000-seat venue stays well under Kafka's message size.
 */
public record EventPublishedMessage(
        UUID eventId,
        UUID organizerId,
        String title,
        String category,
        String venueName,
        String city,
        Instant startsAt,
        int maxSeatsPerOrder,
        WaitingRoom waitingRoom,
        List<PublishedSector> sectors) {

    public static final String TOPIC = "catalog.events";

    public record WaitingRoom(boolean enabled, int batchSize, int intervalSeconds) {}

    public record PublishedSector(UUID sectorId, String name, BigDecimal price, List<PublishedSeat> seats) {}

    public record PublishedSeat(UUID seatId, String row, int number) {}
}
