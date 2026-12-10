package br.dev.erick.soldout.catalog.repository;

import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface EventRepository extends JpaRepository<Event, UUID> {

    /**
     * Published events still ahead. Empty city or pattern means no filter; both ignore case and accents ("sao paulo"
     * finds "São Paulo"). unaccent is a Postgres function Hibernate has no type for, hence the casts.
     */
    String SHOWCASE_FILTER = """
            where event.status = br.dev.erick.soldout.catalog.model.EventStatus.PUBLISHED
              and event.startsAt > :now
              and (:category is null or event.category = :category)
              and (:city = ''
                   or cast(function('unaccent', lower(venue.city)) as String)
                      = cast(function('unaccent', lower(:city)) as String))
              and (:pattern = ''
                   or cast(function('unaccent', lower(concat(event.title, ' ', venue.name, ' ', venue.city))) as String)
                      like cast(function('unaccent', lower(:pattern)) as String) escape '\\')
            """;

    List<Event> findByOrganizerIdOrderByStartsAt(UUID organizerId);

    /** Soonest first. The pattern is a LIKE pattern whose wildcards the caller already escaped with backslash. */
    @Query(
            value = "select event from Event event join fetch event.venue venue " + SHOWCASE_FILTER
                    + " order by event.startsAt, event.id",
            countQuery = "select count(event) from Event event join event.venue venue " + SHOWCASE_FILTER)
    Page<Event> searchShowcase(Instant now, EventCategory category, String city, String pattern, Pageable pageable);
}
