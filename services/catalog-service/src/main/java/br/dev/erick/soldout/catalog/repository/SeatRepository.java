package br.dev.erick.soldout.catalog.repository;

import br.dev.erick.soldout.catalog.model.Seat;
import jakarta.persistence.QueryHint;
import java.util.List;
import java.util.UUID;
import org.hibernate.jpa.HibernateHints;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.jpa.repository.QueryHints;

public interface SeatRepository extends JpaRepository<Seat, UUID> {

    /** Every seat of the venue in map order (sector, row A…Z then AA…, number), read-only to skip dirty checking. */
    @QueryHints(@QueryHint(name = HibernateHints.HINT_READ_ONLY, value = "true"))
    @Query("""
            select seat from Seat seat join fetch seat.sector sector
            where sector.venue.id = :venueId
            order by sector.position, length(seat.rowLabel), seat.rowLabel, seat.number
            """)
    List<Seat> findAllOfVenueInMapOrder(UUID venueId);
}
