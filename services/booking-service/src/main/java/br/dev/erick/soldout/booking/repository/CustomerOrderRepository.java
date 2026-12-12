package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.CustomerOrder;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CustomerOrderRepository extends JpaRepository<CustomerOrder, UUID> {

    @EntityGraph(attributePaths = "items")
    Optional<CustomerOrder> findWithItemsById(UUID orderId);

    @EntityGraph(attributePaths = "items")
    Optional<CustomerOrder> findByHoldId(UUID holdId);

    boolean existsByHoldId(UUID holdId);

    @EntityGraph(attributePaths = "items")
    List<CustomerOrder> findByCustomerIdOrderByCreatedAtDesc(UUID customerId);
}
