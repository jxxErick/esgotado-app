package br.dev.erick.soldout.payment.service;

import br.dev.erick.soldout.payment.client.PspClient;
import br.dev.erick.soldout.payment.config.PaymentProperties;
import br.dev.erick.soldout.payment.exception.PspRejectedException;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import br.dev.erick.soldout.payment.model.CancelOutcome;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.service.method.PaymentMethodHandler;
import io.micrometer.tracing.CurrentTraceContext;
import java.time.Clock;
import java.time.Instant;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionOperations;

/**
 * Creates the charge at the bank, never inside a database transaction: a slow bank must not hold a connection or a
 * row lock (docs/02-design.md §7.1). The payment is already saved when the call goes out, and a second short
 * transaction records what came of it. A charge the bank did not take is tried again by the job below, with longer and
 * longer pauses, while the order is alive (RF20).
 */
@Service
public class ChargeService {

    private static final Logger log = LoggerFactory.getLogger(ChargeService.class);

    private final PaymentRepository payments;
    private final Map<PaymentMethod, PaymentMethodHandler> handlers;
    private final PspClient psp;
    private final RetryBackoff backoff;
    private final TransactionOperations transactions;
    private final TraceHandoff traces;
    private final PaymentProperties properties;
    private final Clock clock;

    public ChargeService(
            PaymentRepository payments,
            List<PaymentMethodHandler> handlers,
            PspClient psp,
            RetryBackoff backoff,
            TransactionOperations transactions,
            TraceHandoff traces,
            PaymentProperties properties,
            Clock clock) {
        this.payments = payments;
        this.handlers = byMethod(handlers);
        this.psp = psp;
        this.backoff = backoff;
        this.transactions = transactions;
        this.traces = traces;
        this.properties = properties;
        this.clock = clock;
    }

    /** Asks the bank for the payment's charge, unless it already has one or no longer wants one. */
    public void charge(UUID paymentId) {
        Payment payment =
                payments.findById(paymentId).filter(Payment::awaitsCharge).orElse(null);
        if (payment == null) {
            return;
        }
        // A retry from the job joins the trace of the order that asked for the charge
        try (CurrentTraceContext.Scope scope = traces.resume(payment.getTraceparent())) {
            requestCharge(payment);
        }
    }

    private void requestCharge(Payment payment) {
        UUID paymentId = payment.getId();
        CreatedCharge charge;
        try {
            charge = handlers.get(payment.getMethod()).charge(payment);
        } catch (PspUnavailableException | PspRejectedException failure) {
            transactions.executeWithoutResult(status -> recordFailure(paymentId, failure));
            return;
        }
        if (!Boolean.TRUE.equals(transactions.execute(status -> recordCharge(paymentId, charge)))) {
            // The order ended while the bank was creating the charge
            cancel(charge.chargeId());
        }
    }

    /** Cancels a charge the order no longer wants; what the bank did comes back in a webhook. */
    public void cancel(String chargeId) {
        try {
            if (psp.cancelCharge(chargeId) == CancelOutcome.ALREADY_PAID) {
                log.info("Charge {} was paid before the cancel; the charge.paid webhook brings the money", chargeId);
            }
        } catch (PspUnavailableException | PspRejectedException failure) {
            // A Pix carries the order's deadline, so the bank expires it by itself anyway
            log.warn("Could not cancel charge {}: {}", chargeId, failure.getMessage());
        }
    }

    /** Tries again the charges whose pause is over; each instance takes a different batch (SKIP LOCKED). */
    @Scheduled(fixedDelayString = "${soldout.payment.retry-interval}")
    public void retryDue() {
        List<UUID> due = transactions.execute(status -> claimDue(clock.instant()));
        if (due != null) {
            due.forEach(this::charge);
        }
    }

    private boolean recordCharge(UUID paymentId, CreatedCharge charge) {
        return payments.findLockedById(paymentId).orElseThrow().recordCharge(charge, clock.instant());
    }

    private void recordFailure(UUID paymentId, RuntimeException failure) {
        Payment payment = payments.findLockedById(paymentId).orElseThrow();
        if (!payment.awaitsCharge()) {
            return;
        }
        Instant now = clock.instant();
        if (payment.isPastDueAt(now)) {
            payment.expire(now);
            log.warn("Gave up charging order {}: its time ran out while the bank was failing", payment.getOrderId());
            return;
        }
        payment.chargeFailed(now, backoff.nextAttemptAt(payment.getAttempts() + 1, now));
        log.warn(
                "Charge for order {} failed {} time(s), next try at {}: {}",
                payment.getOrderId(),
                payment.getAttempts(),
                payment.getNextAttemptAt(),
                failure.getMessage());
    }

    private List<UUID> claimDue(Instant now) {
        List<UUID> claimed = new ArrayList<>();
        for (Payment payment : payments.lockDueCharges(now, properties.retryBatchSize())) {
            if (payment.isPastDueAt(now)) {
                payment.expire(now);
            } else {
                payment.claimUntil(now.plus(properties.claimDuration()));
                claimed.add(payment.getId());
            }
        }
        return claimed;
    }

    private static Map<PaymentMethod, PaymentMethodHandler> byMethod(List<PaymentMethodHandler> handlers) {
        Map<PaymentMethod, PaymentMethodHandler> byMethod = new EnumMap<>(PaymentMethod.class);
        for (PaymentMethodHandler handler : handlers) {
            if (byMethod.put(handler.method(), handler) != null) {
                throw new IllegalStateException("Two handlers for " + handler.method());
            }
        }
        for (PaymentMethod method : PaymentMethod.values()) {
            if (!byMethod.containsKey(method)) {
                throw new IllegalStateException("No handler for " + method);
            }
        }
        return byMethod;
    }
}
