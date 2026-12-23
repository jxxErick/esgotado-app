package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.booking.dto.PaymentDeclinedMessage;
import br.dev.erick.soldout.booking.dto.PaymentRefundedMessage;
import br.dev.erick.soldout.booking.dto.RefundRequestedMessage;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.repository.ProcessedMessageRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.BiConsumer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The end of the saga in booking: what the payment result does to the order (docs/02-design.md §7). Each message is
 * applied once (inbox), with the hold locked before the order, the same order the expiration job uses.
 */
@Service
public class PaymentResultService {

    private static final Logger log = LoggerFactory.getLogger(PaymentResultService.class);

    private final CustomerOrderRepository orders;
    private final HoldRepository holds;
    private final HoldService holdService;
    private final CouponService coupons;
    private final TicketService tickets;
    private final TicketEmailService ticketEmails;
    private final ProcessedMessageRepository processedMessages;
    private final MessagePublisher messages;
    private final BookingMetrics metrics;
    private final Clock clock;

    public PaymentResultService(
            CustomerOrderRepository orders,
            HoldRepository holds,
            HoldService holdService,
            CouponService coupons,
            TicketService tickets,
            TicketEmailService ticketEmails,
            ProcessedMessageRepository processedMessages,
            MessagePublisher messages,
            BookingMetrics metrics,
            Clock clock) {
        this.orders = orders;
        this.holds = holds;
        this.holdService = holdService;
        this.coupons = coupons;
        this.tickets = tickets;
        this.ticketEmails = ticketEmails;
        this.processedMessages = processedMessages;
        this.messages = messages;
        this.metrics = metrics;
        this.clock = clock;
    }

    /**
     * Paid in time: the order is confirmed, the seats sold and the tickets issued and put in line to be e-mailed (RF15). Paid after the order ended:
     * the money goes back (RF18). A payment that beats the expiration job still confirms, since nobody else could take
     * those seats while the hold kept them.
     */
    @Transactional
    public void approved(UUID messageId, PaymentApprovedMessage message) {
        apply(messageId, PaymentApprovedMessage.TYPE, message.orderId(), (hold, order) -> {
            Instant now = clock.instant();
            switch (order.getStatus()) {
                case PENDING_PAYMENT -> {
                    order.confirm(now);
                    holdService.convert(hold, now);
                    List<Ticket> issued = tickets.issue(order, now);
                    ticketEmails.queue(order, now);
                    log.info("Order {} confirmed with {} tickets", order.getId(), issued.size());
                }
                case EXPIRED, CANCELLED -> {
                    String reason = order.getStatus() == OrderStatus.EXPIRED ? "ORDER_EXPIRED" : "ORDER_CANCELLED";
                    order.requestRefund(now);
                    messages.publish(
                            RefundRequestedMessage.TOPIC,
                            order.getId().toString(),
                            new RefundRequestedMessage(order.getId(), reason));
                    log.info("Order {} was paid after it ended ({}); refund requested", order.getId(), reason);
                }
                default -> ignore(order, PaymentApprovedMessage.TYPE);
            }
        });
    }

    /** The card was declined: the order is cancelled and its seats go back on sale (RF16). */
    @Transactional
    public void declined(UUID messageId, PaymentDeclinedMessage message) {
        apply(messageId, PaymentDeclinedMessage.TYPE, message.orderId(), (hold, order) -> {
            if (!order.isAwaitingPayment()) {
                ignore(order, PaymentDeclinedMessage.TYPE);
                return;
            }
            Instant now = clock.instant();
            order.cancel(now);
            coupons.giveBack(order.getEventId(), order.getCouponCode());
            holdService.endWithCancelledOrder(hold, now);
            log.info("Order {} cancelled: payment declined ({})", order.getId(), message.reason());
        });
    }

    /** The late payment went back to the customer (RF18). */
    @Transactional
    public void refunded(UUID messageId, PaymentRefundedMessage message) {
        apply(messageId, PaymentRefundedMessage.TYPE, message.orderId(), (hold, order) -> {
            if (order.getStatus() != OrderStatus.REFUND_PENDING) {
                ignore(order, PaymentRefundedMessage.TYPE);
                return;
            }
            order.markRefunded(clock.instant());
            log.info("Order {} refunded", order.getId());
        });
    }

    private void apply(UUID messageId, String type, UUID orderId, BiConsumer<Hold, CustomerOrder> change) {
        if (processedMessages.markProcessed(messageId, type, clock.instant()) == 0) {
            log.info("Message {} was already applied; skipping it", messageId);
            return;
        }
        Optional<Hold> hold = holds.findLockedByOrderId(orderId);
        if (hold.isEmpty()) {
            // Retrying will not make the order appear: there is nothing to do here
            log.warn("{} for unknown order {}; ignoring it", type, orderId);
            return;
        }
        CustomerOrder order = orders.findWithItemsById(orderId).orElseThrow();
        OrderStatus before = order.getStatus();
        change.accept(hold.get(), order);
        if (order.getStatus() != before) {
            metrics.orderMovedTo(order.getStatus());
        }
    }

    /** A late or repeated result for an order that already moved on: only valid transitions apply (RF19). */
    private static void ignore(CustomerOrder order, String type) {
        log.info("Order {} is {}; {} changes nothing", order.getId(), order.getStatus(), type);
    }
}
