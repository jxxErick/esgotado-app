package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.dto.CreateHoldRequest;
import br.dev.erick.soldout.booking.dto.HoldResponse;
import br.dev.erick.soldout.booking.dto.HoldResponse.AppliedCoupon;
import br.dev.erick.soldout.booking.dto.HoldResponse.TicketOption;
import br.dev.erick.soldout.booking.exception.ActiveHoldException;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.exception.ConflictException;
import br.dev.erick.soldout.booking.exception.ForbiddenException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.exception.SeatUnavailableException;
import br.dev.erick.soldout.booking.model.Coupon;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.HoldStatus;
import br.dev.erick.soldout.booking.model.PricingContext;
import br.dev.erick.soldout.booking.model.SeatClaim;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.service.lock.SeatLockStrategy;
import java.time.Clock;
import java.time.Instant;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Seats a customer keeps for a few minutes while closing the order (RF09, RF10). */
@Service
public class HoldService {

    private final HoldRepository holds;
    private final EventSaleRepository sales;
    private final EventSeatRepository seats;
    private final SeatLockStrategy seatLock;
    private final SeatStatusPublisher seatStatus;
    private final CustomerOrderRepository orders;
    private final OrderService orderService;
    private final PricingService pricing;
    private final CouponService coupons;
    private final QueuePassService queuePasses;
    private final BookingMetrics metrics;
    private final BookingProperties properties;
    private final Clock clock;

    public HoldService(
            HoldRepository holds,
            EventSaleRepository sales,
            EventSeatRepository seats,
            SeatLockStrategy seatLock,
            SeatStatusPublisher seatStatus,
            CustomerOrderRepository orders,
            OrderService orderService,
            PricingService pricing,
            CouponService coupons,
            QueuePassService queuePasses,
            BookingMetrics metrics,
            BookingProperties properties,
            Clock clock) {
        this.holds = holds;
        this.sales = sales;
        this.seats = seats;
        this.seatLock = seatLock;
        this.seatStatus = seatStatus;
        this.orders = orders;
        this.orderService = orderService;
        this.pricing = pricing;
        this.coupons = coupons;
        this.queuePasses = queuePasses;
        this.metrics = metrics;
        this.properties = properties;
        this.clock = clock;
    }

    /**
     * Holds every chosen seat or none. The same Idempotency-Key gives back the hold it created the first time, so a
     * retried request never holds twice. In an event with a waiting room, only a customer let in holds, with the pass
     * (RF26).
     *
     * @param queuePass the X-Queue-Pass header; null for an event without a waiting room
     */
    @Transactional
    public HoldResponse hold(UUID customerId, String idempotencyKey, CreateHoldRequest request, String queuePass) {
        holds.lockCustomer(customerId);
        Optional<Hold> earlier = holds.findByCustomerIdAndIdempotencyKey(customerId, idempotencyKey);
        if (earlier.isPresent()) {
            return view(earlier.get());
        }
        Instant now = clock.instant();
        EventSale sale = saleOnAt(request.eventId(), now);
        if (sale.isWaitingRoomEnabled()) {
            queuePasses.check(queuePass, sale.getId(), customerId, now);
        }
        List<UUID> seatIds = request.seatIds();
        checkChoice(sale, seatIds);
        endExpiredHoldOrRefuse(sale.getId(), customerId, now);

        Hold hold = holds.save(
                Hold.start(sale.getId(), customerId, idempotencyKey, now, now.plus(properties.holdDuration())));
        try {
            seatLock.hold(new SeatClaim(sale.getId(), hold.getId(), seatIds, hold.getExpiresAt()));
        } catch (SeatUnavailableException taken) {
            metrics.holdRefused();
            throw taken;
        }
        seatStatus.publishAfterCommit(sale.getId(), seatIds, SeatStatus.HELD);
        metrics.holdCreated();
        return view(hold);
    }

    /**
     * The hold as the checkout shows it. A coupon prices it as the order would; asking takes none of its uses.
     *
     * @param couponCode the code the buyer typed; null or blank for none
     */
    @Transactional(readOnly = true)
    public HoldResponse get(UUID holdId, UUID customerId, String couponCode) {
        Hold hold = holds.findById(holdId).orElseThrow(HoldService::holdNotFound);
        requireOwner(hold, customerId);
        return view(hold, coupons.usable(hold.getEventId(), couponCode));
    }

    /** The customer lets the seats go before ordering (RF10); once the order exists, the order decides. */
    @Transactional
    public void release(UUID holdId, UUID customerId) {
        Hold hold = holds.findLockedById(holdId).orElseThrow(HoldService::holdNotFound);
        requireOwner(hold, customerId);
        if (orders.existsByHoldId(holdId)) {
            throw new ConflictException("Essa reserva já virou um pedido.");
        }
        hold.release(clock.instant());
        freeSeats(hold);
    }

    /**
     * Ends a hold whose time is up and frees its seats; an order still waiting for its payment expires with it. The
     * caller has the hold's row locked.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void expire(Hold hold, Instant now) {
        hold.expire(now);
        freeSeats(hold);
        orderService.expireWithHold(hold, now);
    }

    /** The order was paid: its seats are sold for good (RF15). The caller has the hold's row locked. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void convert(Hold hold, Instant now) {
        hold.convert(now);
        List<UUID> sold = seatLock.sell(hold.getEventId(), hold.getId());
        seatStatus.publishAfterCommit(hold.getEventId(), sold, SeatStatus.SOLD);
    }

    /** The order was cancelled: its seats go back on sale (RF16). The caller has the hold's row locked. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void endWithCancelledOrder(Hold hold, Instant now) {
        hold.release(now);
        freeSeats(hold);
    }

    private EventSale saleOnAt(UUID eventId, Instant now) {
        EventSale sale =
                sales.findById(eventId).orElseThrow(() -> new NotFoundException(EventSaleService.SALE_NOT_FOUND));
        if (sale.isOverAt(now)) {
            throw new BusinessRuleException("As vendas deste evento já terminaram.");
        }
        return sale;
    }

    private void checkChoice(EventSale sale, List<UUID> seatIds) {
        if (new HashSet<>(seatIds).size() < seatIds.size()) {
            throw new BusinessRuleException("Cada assento só pode aparecer uma vez.");
        }
        int limit = sale.getMaxSeatsPerOrder();
        if (seatIds.size() > limit) {
            throw new BusinessRuleException("Neste evento dá para segurar até "
                    + (limit == 1 ? "1 assento" : limit + " assentos") + " por vez.");
        }
        if (seats.countByEventIdAndSeatIdIn(sale.getId(), seatIds) < seatIds.size()) {
            throw new BusinessRuleException("Algum assento escolhido não é deste evento.");
        }
    }

    /** One active hold per customer per event (RF09). One whose time is up but the job has not reached ends here. */
    private void endExpiredHoldOrRefuse(UUID eventId, UUID customerId, Instant now) {
        Optional<Hold> active = holds.findByEventIdAndCustomerIdAndStatus(eventId, customerId, HoldStatus.ACTIVE);
        if (active.isEmpty()) {
            return;
        }
        if (!active.get().isExpiredAt(now)) {
            throw new ActiveHoldException(active.get().getId());
        }
        expire(active.get(), now);
    }

    private void freeSeats(Hold hold) {
        List<UUID> freed = seatLock.release(hold.getEventId(), hold.getId());
        seatStatus.publishAfterCommit(hold.getEventId(), freed, SeatStatus.AVAILABLE);
    }

    private HoldResponse view(Hold hold) {
        return view(hold, Optional.empty());
    }

    private HoldResponse view(Hold hold, Optional<Coupon> coupon) {
        int percentOff = coupon.map(Coupon::getPercentOff).orElse(0);
        return HoldResponse.of(
                hold,
                seats.findByHoldIdOrderByPosition(hold.getId()),
                seat -> ticketOptions(seat, percentOff),
                coupon.map(AppliedCoupon::of).orElse(null));
    }

    /** Every ticket type priced by the order's own rules, so a new rule changes the checkout without touching it. */
    private List<TicketOption> ticketOptions(EventSeat seat, int couponPercentOff) {
        return Arrays.stream(TicketType.values())
                .map(type -> TicketOption.of(
                        type, pricing.price(new PricingContext(seat.getPrice(), type, couponPercentOff))))
                .toList();
    }

    private static void requireOwner(Hold hold, UUID customerId) {
        if (!hold.isOwnedBy(customerId)) {
            throw new ForbiddenException("Essa reserva é de outra pessoa.");
        }
    }

    private static NotFoundException holdNotFound() {
        return new NotFoundException("Reserva não encontrada.");
    }
}
