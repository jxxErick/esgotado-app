package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.EventSale;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EventSaleRepository extends JpaRepository<EventSale, UUID> {}
