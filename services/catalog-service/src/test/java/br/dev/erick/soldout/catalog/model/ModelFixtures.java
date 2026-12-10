package br.dev.erick.soldout.catalog.model;

import static java.time.temporal.ChronoUnit.DAYS;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Map;
import java.util.UUID;
import org.springframework.test.util.ReflectionTestUtils;

/** Model objects for unit tests, with the ids the database would have given them. */
public final class ModelFixtures {

    public static final UUID ORGANIZER = UUID.fromString("6b1f3c2a-0000-4000-8000-000000000001");
    public static final UUID OTHER_ORGANIZER = UUID.fromString("6b1f3c2a-0000-4000-8000-000000000002");
    public static final Instant NOW = Instant.parse("2026-12-10T15:00:00Z");
    public static final Clock CLOCK = Clock.fixed(NOW, ZoneOffset.UTC);

    private ModelFixtures() {}

    /** Arena Centro, in São Paulo: Pista (2 rows of 5) and Camarote (1 row of 4). */
    public static Venue venue() {
        Venue venue = new Venue(ORGANIZER, "Arena Centro", "São Paulo", "Av. Paulista, 1000", NOW);
        venue.addSector("Pista", 2, 5);
        venue.addSector("Camarote", 1, 4);
        venue.getSectors().forEach(ModelFixtures::withId);
        return withId(venue);
    }

    public static Sector pista(Venue venue) {
        return venue.getSectors().getFirst();
    }

    public static Sector camarote(Venue venue) {
        return venue.getSectors().get(1);
    }

    /** A show 30 days ahead, without a waiting room. */
    public static EventDetails details() {
        return new EventDetails(
                "Noite do Rock",
                "Três bandas, uma noite.",
                EventCategory.SHOW,
                NOW.plus(30, DAYS),
                4,
                WaitingRoom.off());
    }

    public static Event draft(Venue venue) {
        return withId(Event.draft(ORGANIZER, venue, details(), NOW));
    }

    /** Pista at R$ 150 and Camarote at R$ 400. */
    public static Map<UUID, BigDecimal> prices(Venue venue) {
        return Map.of(
                pista(venue).getId(), new BigDecimal("150.00"),
                camarote(venue).getId(), new BigDecimal("400.00"));
    }

    public static Event published(Venue venue) {
        Event event = draft(venue);
        event.replacePrices(prices(venue));
        event.publish(NOW);
        return event;
    }

    public static Seat seat(Sector sector, String row, int number) {
        return withId(new Seat(sector, row, number));
    }

    public static <T> T withId(T entity) {
        ReflectionTestUtils.setField(entity, "id", UUID.randomUUID());
        return entity;
    }
}
