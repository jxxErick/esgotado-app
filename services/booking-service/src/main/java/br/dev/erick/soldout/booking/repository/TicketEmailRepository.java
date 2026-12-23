package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.TicketEmail;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface TicketEmailRepository extends JpaRepository<TicketEmail, UUID> {

    /** E-mails due that no other instance is claiming right now, the oldest first (SKIP LOCKED). */
    @Query(value = """
            select * from ticket_email
             where status = 'QUEUED' and next_attempt_at <= :now
             order by next_attempt_at
             limit :limit
               for update skip locked
            """, nativeQuery = true)
    List<TicketEmail> lockDue(Instant now, int limit);
}
