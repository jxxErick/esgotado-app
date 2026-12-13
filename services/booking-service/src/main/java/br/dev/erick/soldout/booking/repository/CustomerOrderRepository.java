package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.model.SectorRevenue;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface CustomerOrderRepository extends JpaRepository<CustomerOrder, UUID> {

    @EntityGraph(attributePaths = "items")
    Optional<CustomerOrder> findWithItemsById(UUID orderId);

    @EntityGraph(attributePaths = "items")
    Optional<CustomerOrder> findByHoldId(UUID holdId);

    boolean existsByHoldId(UUID holdId);

    @EntityGraph(attributePaths = "items")
    List<CustomerOrder> findByCustomerIdOrderByCreatedAtDesc(UUID customerId);

    long countByEventIdAndStatus(UUID eventId, OrderStatus status);

    /**
     * The sales report's money: tickets and fees of the event's paid orders, per sector (RF27). An order that was
     * paid too late and went back to the customer is not money of the event.
     */
    @Query("""
            select new br.dev.erick.soldout.booking.model.SectorRevenue(
                       seat.sectorId,
                       count(item),
                       sum(case when item.ticketType = br.dev.erick.soldout.booking.model.TicketType.HALF
                                then 1 else 0 end),
                       sum(item.unitPrice),
                       sum(item.serviceFee))
              from OrderItem item
              join item.order paid
              join EventSeat seat on seat.eventId = paid.eventId and seat.seatId = item.seatId
             where paid.eventId = :eventId
               and paid.status = br.dev.erick.soldout.booking.model.OrderStatus.CONFIRMED
             group by seat.sectorId
            """)
    List<SectorRevenue> revenueBySector(UUID eventId);
}
