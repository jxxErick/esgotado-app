package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.Ticket;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TicketRepository extends JpaRepository<Ticket, UUID> {

    List<Ticket> findByCustomerIdOrderByIssuedAtDescRowLabelAscNumberAsc(UUID customerId);

    List<Ticket> findByOrderIdOrderByRowLabelAscNumberAsc(UUID orderId);
}
