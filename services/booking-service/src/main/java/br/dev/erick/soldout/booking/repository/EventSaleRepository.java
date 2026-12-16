package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.EventSale;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EventSaleRepository extends JpaRepository<EventSale, UUID> {

    /** The events whose waiting room still lets people in: the sale ends when the show starts. */
    List<EventSale> findByWaitingRoomEnabledTrueAndStartsAtAfter(Instant now);

    /** The shows a gate can work, soonest first. */
    List<EventSale> findTop50ByStartsAtAfterOrderByStartsAtAsc(Instant since);
}
