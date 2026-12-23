package br.dev.erick.soldout.booking.model;

import br.dev.erick.soldout.booking.exception.ConflictException;
import jakarta.persistence.CascadeType;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import jakarta.persistence.Version;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * What the customer buys from a hold (RF12). It waits for the payment until the hold expires; the payment result and
 * the expiration both lock the hold first, so they never decide the same order at once (docs/02-design.md §7).
 */
@Entity
public class CustomerOrder {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    private UUID holdId;
    private UUID eventId;
    private UUID customerId;

    @Enumerated(EnumType.STRING)
    private OrderStatus status;

    @Enumerated(EnumType.STRING)
    private PaymentMethod paymentMethod;

    private BigDecimal totalAmount;

    /** The coupon this order took one use of; null without one. */
    private String couponCode;

    /** Where the tickets go once it is paid; null when the buyer has no confirmed address. */
    private String ticketEmail;

    private Instant expiresAt;
    private Instant createdAt;
    private Instant updatedAt;
    private Instant confirmedAt;

    @OneToMany(mappedBy = "order", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("position")
    private List<OrderItem> items = new ArrayList<>();

    @Version
    private long version;

    protected CustomerOrder() {}

    private CustomerOrder(Hold hold, PaymentMethod paymentMethod, String couponCode, String ticketEmail, Instant now) {
        this.holdId = hold.getId();
        this.eventId = hold.getEventId();
        this.customerId = hold.getCustomerId();
        this.paymentMethod = paymentMethod;
        this.status = OrderStatus.PENDING_PAYMENT;
        this.totalAmount = BigDecimal.ZERO;
        this.couponCode = couponCode;
        this.ticketEmail = ticketEmail;
        this.expiresAt = hold.getExpiresAt();
        this.createdAt = now;
        this.updatedAt = now;
    }

    /**
     * The order takes the hold's seats, in seat-map order, and its time: paying is part of the hold's minutes.
     *
     * @param couponCode the coupon the seats were priced with; null without one
     * @param ticketEmail where the tickets go once it is paid; null without an address
     */
    public static CustomerOrder place(
            Hold hold,
            PaymentMethod paymentMethod,
            List<PricedSeat> seats,
            String couponCode,
            String ticketEmail,
            Instant now) {
        CustomerOrder order = new CustomerOrder(hold, paymentMethod, couponCode, ticketEmail, now);
        for (PricedSeat seat : seats) {
            OrderItem item = new OrderItem(order, order.items.size(), seat);
            order.items.add(item);
            order.totalAmount = order.totalAmount.add(item.total());
        }
        return order;
    }

    /** The payment came in time (RF15). */
    public void confirm(Instant now) {
        moveTo(OrderStatus.CONFIRMED, now);
        confirmedAt = now;
    }

    /** The bank declined the card (RF16). */
    public void cancel(Instant now) {
        moveTo(OrderStatus.CANCELLED, now);
    }

    /** Time ran out with the hold (RF17). */
    public void expire(Instant now) {
        moveTo(OrderStatus.EXPIRED, now);
    }

    /** The money arrived after the order ended: it goes back to the customer (RF18). */
    public void requestRefund(Instant now) {
        moveTo(OrderStatus.REFUND_PENDING, now);
    }

    public void markRefunded(Instant now) {
        moveTo(OrderStatus.REFUNDED, now);
    }

    public boolean isAwaitingPayment() {
        return status == OrderStatus.PENDING_PAYMENT;
    }

    public boolean isOwnedBy(UUID userId) {
        return customerId.equals(userId);
    }

    private void moveTo(OrderStatus next, Instant now) {
        if (!status.canMoveTo(next)) {
            throw new ConflictException("Esse pedido já foi encerrado.");
        }
        status = next;
        updatedAt = now;
    }

    public String getCouponCode() {
        return couponCode;
    }

    public String getTicketEmail() {
        return ticketEmail;
    }

    public UUID getId() {
        return id;
    }

    public UUID getHoldId() {
        return holdId;
    }

    public UUID getEventId() {
        return eventId;
    }

    public UUID getCustomerId() {
        return customerId;
    }

    public OrderStatus getStatus() {
        return status;
    }

    public PaymentMethod getPaymentMethod() {
        return paymentMethod;
    }

    public BigDecimal getTotalAmount() {
        return totalAmount;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public Instant getConfirmedAt() {
        return confirmedAt;
    }

    public List<OrderItem> getItems() {
        return List.copyOf(items);
    }
}
