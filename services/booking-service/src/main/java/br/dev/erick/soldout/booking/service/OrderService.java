package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.CreateOrderRequest;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest.TicketChoice;
import br.dev.erick.soldout.booking.dto.OrderExpiredMessage;
import br.dev.erick.soldout.booking.dto.OrderPlacedMessage;
import br.dev.erick.soldout.booking.dto.OrderResponse;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.exception.ConflictException;
import br.dev.erick.soldout.booking.exception.ForbiddenException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.Buyer;
import br.dev.erick.soldout.booking.model.Coupon;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.PricedSeat;
import br.dev.erick.soldout.booking.model.PricingContext;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Closing the order of a hold (RF12). The order goes out to the payment service through the outbox, in the same
 * transaction that saves it.
 */
@Service
public class OrderService {

    private static final Logger log = LoggerFactory.getLogger(OrderService.class);

    private final CustomerOrderRepository orders;
    private final HoldRepository holds;
    private final EventSeatRepository seats;
    private final EventSaleRepository sales;
    private final PricingService pricing;
    private final CouponService coupons;
    private final MessagePublisher messages;
    private final BookingMetrics metrics;
    private final Clock clock;

    public OrderService(
            CustomerOrderRepository orders,
            HoldRepository holds,
            EventSeatRepository seats,
            EventSaleRepository sales,
            PricingService pricing,
            CouponService coupons,
            MessagePublisher messages,
            BookingMetrics metrics,
            Clock clock) {
        this.orders = orders;
        this.holds = holds;
        this.seats = seats;
        this.sales = sales;
        this.pricing = pricing;
        this.coupons = coupons;
        this.messages = messages;
        this.metrics = metrics;
        this.clock = clock;
    }

    /**
     * One order per hold: asking again for the same hold gives back the order it already has. The hold's row lock makes
     * two simultaneous requests wait for each other, and the expiration job wait for both.
     */
    @Transactional
    public OrderResponse place(Buyer buyer, CreateOrderRequest request) {
        Hold hold = holds.findLockedById(request.holdId())
                .orElseThrow(() -> new NotFoundException("Reserva não encontrada."));
        if (!hold.isOwnedBy(buyer.id())) {
            throw new ForbiddenException("Essa reserva é de outra pessoa.");
        }
        Optional<CustomerOrder> earlier = orders.findByHoldId(hold.getId());
        if (earlier.isPresent()) {
            return view(earlier.get());
        }
        Instant now = clock.instant();
        if (!hold.isActive()) {
            throw new ConflictException("Essa reserva já foi encerrada.");
        }
        if (hold.isExpiredAt(now)) {
            throw new ConflictException("O tempo da reserva acabou. Escolha os assentos de novo.");
        }
        Optional<Coupon> coupon = coupons.usable(hold.getEventId(), request.couponCode());
        List<PricedSeat> priced = priced(
                hold, request.tickets(), coupon.map(Coupon::getPercentOff).orElse(0));
        // Last before saving: taking a use locks the coupon's row until the commit, and other orders with it wait
        coupon.ifPresent(coupons::take);
        CustomerOrder order = orders.save(CustomerOrder.place(
                hold,
                request.paymentMethod(),
                priced,
                coupon.map(Coupon::getCode).orElse(null),
                buyer.ticketEmail(),
                now));
        messages.publish(OrderPlacedMessage.TOPIC, order.getId().toString(), OrderPlacedMessage.of(order));
        metrics.orderMovedTo(order.getStatus());
        log.info(
                "Order {} placed: {} seats, {}", order.getId(), order.getItems().size(), order.getPaymentMethod());
        return view(order);
    }

    @Transactional(readOnly = true)
    public OrderResponse get(UUID orderId, UUID customerId) {
        CustomerOrder order =
                orders.findWithItemsById(orderId).orElseThrow(() -> new NotFoundException("Pedido não encontrado."));
        if (!order.isOwnedBy(customerId)) {
            throw new ForbiddenException("Esse pedido é de outra pessoa.");
        }
        return view(order);
    }

    /** "Meus pedidos", newest first. */
    @Transactional(readOnly = true)
    public List<OrderResponse> list(UUID customerId) {
        List<CustomerOrder> owned = orders.findByCustomerIdOrderByCreatedAtDesc(customerId);
        Map<UUID, EventSale> salesById =
                sales
                        .findAllById(owned.stream()
                                .map(CustomerOrder::getEventId)
                                .distinct()
                                .toList())
                        .stream()
                        .collect(Collectors.toMap(EventSale::getId, Function.identity()));
        return owned.stream()
                .map(order -> OrderResponse.of(order, salesById.get(order.getEventId())))
                .toList();
    }

    /**
     * The hold ran out of time with its order still unpaid: the order expires too, and the payment service hears it
     * to cancel the charge (RF17). The caller has the hold's row locked.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void expireWithHold(Hold hold, Instant now) {
        orders.findByHoldId(hold.getId())
                .filter(CustomerOrder::isAwaitingPayment)
                .ifPresent(order -> {
                    order.expire(now);
                    coupons.giveBack(order.getEventId(), order.getCouponCode());
                    messages.publish(
                            OrderExpiredMessage.TOPIC,
                            order.getId().toString(),
                            new OrderExpiredMessage(order.getId()));
                    metrics.orderMovedTo(order.getStatus());
                    log.info("Order {} expired without payment", order.getId());
                });
    }

    /** The customer picks inteira or meia for exactly the seats the hold keeps, each one once. */
    private List<PricedSeat> priced(Hold hold, List<TicketChoice> tickets, int couponPercentOff) {
        List<EventSeat> held = seats.findByHoldIdOrderByPosition(hold.getId());
        Map<UUID, TicketType> typeBySeat = new HashMap<>();
        tickets.forEach(ticket -> typeBySeat.merge(ticket.seatId(), ticket.type(), (first, again) -> {
            throw new BusinessRuleException("Cada assento só pode aparecer uma vez.");
        }));
        Set<UUID> heldSeatIds = held.stream().map(EventSeat::getSeatId).collect(Collectors.toSet());
        if (!typeBySeat.keySet().equals(heldSeatIds)) {
            throw new BusinessRuleException("Escolha inteira ou meia para cada assento da reserva.");
        }
        return held.stream()
                .map(seat -> {
                    TicketType type = typeBySeat.get(seat.getSeatId());
                    return new PricedSeat(
                            seat, type, pricing.price(new PricingContext(seat.getPrice(), type, couponPercentOff)));
                })
                .toList();
    }

    private OrderResponse view(CustomerOrder order) {
        EventSale sale = sales.findById(order.getEventId()).orElseThrow();
        return OrderResponse.of(order, sale);
    }
}
