package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.SectorSeatCount;
import jakarta.persistence.QueryHint;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.hibernate.jpa.HibernateHints;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.jpa.repository.QueryHints;

public interface EventSeatRepository extends JpaRepository<EventSeat, UUID> {

    /** The whole seat map in the order the catalog published it, read-only to skip dirty checking. */
    @QueryHints(@QueryHint(name = HibernateHints.HINT_READ_ONLY, value = "true"))
    List<EventSeat> findByEventIdOrderByPosition(UUID eventId);

    List<EventSeat> findByHoldIdOrderByPosition(UUID holdId);

    long countByEventId(UUID eventId);

    /** The sales report's seats: one row per sector and status (RF27). */
    @Query("""
            select new br.dev.erick.soldout.booking.model.SectorSeatCount(
                       seat.sectorId, seat.sectorName, seat.price, min(seat.position), seat.status, count(seat))
              from EventSeat seat
             where seat.eventId = :eventId
             group by seat.sectorId, seat.sectorName, seat.price, seat.status
            """)
    List<SectorSeatCount> countBySectorAndStatus(UUID eventId);

    long countByEventIdAndSeatIdIn(UUID eventId, Collection<UUID> seatIds);

    @Query("""
            select seat.seatId from EventSeat seat
             where seat.holdId = :holdId and seat.status = br.dev.erick.soldout.booking.model.SeatStatus.HELD
             order by seat.position
            """)
    List<UUID> findHeldSeatIds(UUID holdId);

    /**
     * Holds the seats that are still available and returns how many it held: fewer than asked means someone got one
     * first, and the caller rolls back. The rows are locked in seat order, so two overlapping claims wait for each
     * other instead of deadlocking; the one that waited reads the row again after the other commits and no longer
     * finds it AVAILABLE (docs/02-design.md §5).
     */
    @Modifying(flushAutomatically = true)
    @Query(value = """
            update event_seat
               set status = 'HELD', hold_id = :holdId, version = version + 1, updated_at = :now
             where id in (select id from event_seat
                           where event_id = :eventId and seat_id in (:seatIds) and status = 'AVAILABLE'
                           order by seat_id
                             for update)
            """, nativeQuery = true)
    int holdAvailable(UUID eventId, Collection<UUID> seatIds, UUID holdId, Instant now);

    /** Frees whatever the hold still holds and returns how many seats that was. */
    @Modifying(flushAutomatically = true)
    @Query(value = """
            update event_seat
               set status = 'AVAILABLE', hold_id = null, version = version + 1, updated_at = :now
             where hold_id = :holdId and status = 'HELD'
            """, nativeQuery = true)
    int releaseHeld(UUID holdId, Instant now);

    /** The order was paid: what the hold still holds is sold, and keeps the hold id to say who bought it. */
    @Modifying(flushAutomatically = true)
    @Query(value = """
            update event_seat
               set status = 'SOLD', version = version + 1, updated_at = :now
             where hold_id = :holdId and status = 'HELD'
            """, nativeQuery = true)
    int sellHeld(UUID holdId, Instant now);
}
