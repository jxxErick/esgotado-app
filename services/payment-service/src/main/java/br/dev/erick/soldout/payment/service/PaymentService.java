package br.dev.erick.soldout.payment.service;

import br.dev.erick.soldout.payment.config.PaymentProperties;
import br.dev.erick.soldout.payment.dto.OrderExpiredMessage;
import br.dev.erick.soldout.payment.dto.OrderPlacedMessage;
import br.dev.erick.soldout.payment.dto.PaymentResponse;
import br.dev.erick.soldout.payment.exception.ForbiddenException;
import br.dev.erick.soldout.payment.exception.NotFoundException;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.repository.ProcessedMessageRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionOperations;

/**
 * The payment's side of the order's life (docs/02-design.md §7): a placed order gets its payment and charge, an order
 * that ran out of time gets its charge cancelled, and the payment screen reads where it stands.
 */
@Service
public class PaymentService {

    private static final Logger log = LoggerFactory.getLogger(PaymentService.class);

    private final PaymentRepository payments;
    private final ProcessedMessageRepository inbox;
    private final ChargeService charges;
    private final TransactionOperations transactions;
    private final TraceHandoff traces;
    private final PaymentProperties properties;
    private final Clock clock;

    public PaymentService(
            PaymentRepository payments,
            ProcessedMessageRepository inbox,
            ChargeService charges,
            TransactionOperations transactions,
            TraceHandoff traces,
            PaymentProperties properties,
            Clock clock) {
        this.payments = payments;
        this.inbox = inbox;
        this.charges = charges;
        this.transactions = transactions;
        this.traces = traces;
        this.properties = properties;
        this.clock = clock;
    }

    /** Saves the payment, then asks the bank for the charge once that is committed (T3.3). */
    public void orderPlaced(UUID messageId, OrderPlacedMessage order) {
        Optional<UUID> paymentId = transactions.execute(status -> register(messageId, order));
        if (paymentId != null) {
            paymentId.ifPresent(charges::charge);
        }
    }

    /** The order ran out of time: no more charging, and the charge at the bank is cancelled if there is one (RF17). */
    public void orderExpired(UUID messageId, OrderExpiredMessage order) {
        Optional<String> chargeId = transactions.execute(status -> endUnpaid(messageId, order.orderId()));
        if (chargeId != null) {
            chargeId.ifPresent(charges::cancel);
        }
    }

    @Transactional(readOnly = true)
    public PaymentResponse get(UUID orderId, UUID userId) {
        Payment payment =
                payments.findByOrderId(orderId).orElseThrow(() -> new NotFoundException("Pagamento não encontrado."));
        if (!payment.isOwnedBy(userId)) {
            throw new ForbiddenException("Esse pagamento é de outra pessoa.");
        }
        return PaymentResponse.of(payment);
    }

    private Optional<UUID> register(UUID messageId, OrderPlacedMessage order) {
        Instant now = clock.instant();
        if (inbox.markProcessed(messageId, OrderPlacedMessage.TYPE, now) == 0
                || payments.existsByOrderId(order.orderId())) {
            return Optional.empty();
        }
        // The first attempt runs right after the commit; until then the retry job leaves this payment alone
        Payment payment = Payment.register(
                order.orderId(),
                order.customerId(),
                order.amount(),
                order.paymentMethod(),
                order.expiresAt(),
                now,
                now.plus(properties.claimDuration()));
        payment.keepTrace(traces.current());
        if (payment.isPastDueAt(now)) {
            // Read after the order's time ran out, as after this service was down: its OrderExpired comes next
            payment.expire(now);
            payments.save(payment);
            log.warn("Order {} arrived already past due; no charge created", order.orderId());
            return Optional.empty();
        }
        return Optional.of(payments.save(payment).getId());
    }

    private Optional<String> endUnpaid(UUID messageId, UUID orderId) {
        Instant now = clock.instant();
        if (inbox.markProcessed(messageId, OrderExpiredMessage.TYPE, now) == 0) {
            return Optional.empty();
        }
        Payment payment = payments.findLockedByOrderId(orderId).orElse(null);
        if (payment == null) {
            log.warn("Order {} expired without a payment here", orderId);
            return Optional.empty();
        }
        if (payment.getPspChargeId() == null) {
            // Nothing at the bank yet; an attempt still in flight cancels its own charge when it sees this
            payment.expire(now);
            return Optional.empty();
        }
        // An approved payment stays approved: booking asks for the refund (docs/02-design.md §7.2)
        return payment.cancel(now) ? Optional.of(payment.getPspChargeId()) : Optional.empty();
    }
}
