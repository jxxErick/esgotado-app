package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.Ticket;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

public interface TicketRepository extends JpaRepository<Ticket, UUID> {

    List<Ticket> findByCustomerIdOrderByIssuedAtDescRowLabelAscNumberAsc(UUID customerId);

    List<Ticket> findByOrderIdOrderByRowLabelAscNumberAsc(UUID orderId);

    /**
     * The gate's read (docs/02-design.md §7.4): only a VALID ticket changes, so of two gates reading it at once, the
     * second waits for the first one's row lock and then finds it USED (RF23). Returns 1 for the read that let it in.
     * Clears the persistence context, so a losing read loads what the winner wrote.
     */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query(value = """
            update ticket
               set status = 'USED', checked_in_at = :now, checked_in_gate = :gate, version = version + 1
             where id = :ticketId and status = 'VALID'
            """, nativeQuery = true)
    int checkIn(UUID ticketId, Instant now, String gate);
}
