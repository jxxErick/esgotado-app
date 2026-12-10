package br.dev.erick.soldout.fixture.good.repository;

import br.dev.erick.soldout.fixture.good.model.Ticket;
import java.util.Optional;
import org.springframework.data.repository.Repository;

public interface TicketRepository extends Repository<Ticket, Long> {

    Optional<Ticket> findById(long id);
}
