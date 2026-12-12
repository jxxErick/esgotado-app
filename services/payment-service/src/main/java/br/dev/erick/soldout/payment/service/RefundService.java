package br.dev.erick.soldout.payment.service;

import br.dev.erick.soldout.payment.client.PspClient;
import br.dev.erick.soldout.payment.config.PaymentProperties;
import br.dev.erick.soldout.payment.dto.RefundRequestedMessage;
import br.dev.erick.soldout.payment.exception.PspRejectedException;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.Refund;
import br.dev.erick.soldout.payment.model.RefundReceipt;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.repository.ProcessedMessageRepository;
import br.dev.erick.soldout.payment.repository.RefundRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionOperations;

/**
 * Gives a late payment back, whole (RF18, T3.7). Booking asks once the order has ended; the bank is called outside any
 * transaction, as for the charge, and a refund it did not take is tried again until it does. The charge.refunded
 * webhook completes it.
 */
@Service
public class RefundService {

    private static final Logger log = LoggerFactory.getLogger(RefundService.class);

    private final RefundRepository refunds;
    private final PaymentRepository payments;
    private final ProcessedMessageRepository inbox;
    private final PspClient psp;
    private final RetryBackoff backoff;
    private final TransactionOperations transactions;
    private final PaymentProperties properties;
    private final Clock clock;

    public RefundService(
            RefundRepository refunds,
            PaymentRepository payments,
            ProcessedMessageRepository inbox,
            PspClient psp,
            RetryBackoff backoff,
            TransactionOperations transactions,
            PaymentProperties properties,
            Clock clock) {
        this.refunds = refunds;
        this.payments = payments;
        this.inbox = inbox;
        this.psp = psp;
        this.backoff = backoff;
        this.transactions = transactions;
        this.properties = properties;
        this.clock = clock;
    }

    /** Opens the refund, then sends it to the bank once that is committed. */
    public void refundRequested(UUID messageId, RefundRequestedMessage request) {
        Optional<UUID> refundId = transactions.execute(status -> open(messageId, request));
        if (refundId != null) {
            refundId.ifPresent(this::send);
        }
    }

    /** Sends the refund to the bank, unless the bank already has it. */
    public void send(UUID refundId) {
        Refund refund = refunds.findById(refundId).filter(Refund::awaitsSending).orElse(null);
        if (refund == null) {
            return;
        }
        String chargeId = payments.findById(refund.getPaymentId()).orElseThrow().getPspChargeId();
        RefundReceipt receipt;
        try {
            receipt = psp.refund(refund.refundOrder(chargeId));
        } catch (PspUnavailableException | PspRejectedException failure) {
            transactions.executeWithoutResult(status -> recordFailure(refundId, failure));
            return;
        }
        transactions.executeWithoutResult(
                status -> refunds.findLockedById(refundId).orElseThrow().recordSent(receipt));
    }

    @Scheduled(fixedDelayString = "${soldout.payment.retry-interval}")
    public void retryDue() {
        List<UUID> due = transactions.execute(status -> claimDue(clock.instant()));
        if (due != null) {
            due.forEach(this::send);
        }
    }

    private Optional<UUID> open(UUID messageId, RefundRequestedMessage request) {
        Instant now = clock.instant();
        if (inbox.markProcessed(messageId, RefundRequestedMessage.TYPE, now) == 0) {
            return Optional.empty();
        }
        Payment payment = payments.findLockedByOrderId(request.orderId())
                .filter(Payment::isApproved)
                .orElse(null);
        if (payment == null) {
            log.warn("Refund asked for order {}, which has no approved payment", request.orderId());
            return Optional.empty();
        }
        if (refunds.existsByPaymentId(payment.getId())) {
            return Optional.empty();
        }
        Refund refund = Refund.request(payment, request.reason(), now, now.plus(properties.claimDuration()));
        return Optional.of(refunds.save(refund).getId());
    }

    private void recordFailure(UUID refundId, RuntimeException failure) {
        Refund refund = refunds.findLockedById(refundId).orElseThrow();
        if (!refund.awaitsSending()) {
            return;
        }
        refund.sendFailed(backoff.nextAttemptAt(refund.getAttempts() + 1, clock.instant()));
        log.warn(
                "Refund {} failed {} time(s), next try at {}: {}",
                refundId,
                refund.getAttempts(),
                refund.getNextAttemptAt(),
                failure.getMessage());
    }

    private List<UUID> claimDue(Instant now) {
        List<UUID> claimed = new ArrayList<>();
        for (Refund refund : refunds.lockDue(now, properties.retryBatchSize())) {
            refund.claimUntil(now.plus(properties.claimDuration()));
            claimed.add(refund.getId());
        }
        return claimed;
    }
}
