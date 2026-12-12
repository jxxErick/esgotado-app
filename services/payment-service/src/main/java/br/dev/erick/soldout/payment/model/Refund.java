package br.dev.erick.soldout.payment.model;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Version;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Giving a late payment back, whole (RF18). Retried like a charge until the bank takes it. */
@Entity
public class Refund {

    /** Known before the row exists: it is the Idempotency-Key of the refund. */
    @Id
    private UUID id;

    private UUID paymentId;
    private BigDecimal amount;

    @Enumerated(EnumType.STRING)
    private RefundStatus status;

    /** Why booking asked for it: ORDER_EXPIRED or ORDER_CANCELLED. */
    private String reason;

    private String pspRefundId;
    private int attempts;
    private Instant nextAttemptAt;
    private Instant createdAt;
    private Instant completedAt;

    @Version
    private Long version;

    protected Refund() {}

    private Refund(Payment payment, String reason, Instant now, Instant firstAttemptAt) {
        this.id = UUID.randomUUID();
        this.paymentId = payment.getId();
        this.amount = payment.getAmount();
        this.reason = reason;
        this.status = RefundStatus.REQUESTED;
        this.createdAt = now;
        this.nextAttemptAt = firstAttemptAt;
    }

    public static Refund request(Payment payment, String reason, Instant now, Instant firstAttemptAt) {
        return new Refund(payment, reason, now, firstAttemptAt);
    }

    public RefundOrder refundOrder(String chargeId) {
        return new RefundOrder(id, chargeId);
    }

    /** The bank took it; the webhook completes it. */
    public void recordSent(RefundReceipt receipt) {
        pspRefundId = receipt.refundId();
        nextAttemptAt = null;
    }

    public void sendFailed(Instant retryAt) {
        attempts++;
        nextAttemptAt = retryAt;
    }

    public void claimUntil(Instant until) {
        nextAttemptAt = until;
    }

    public void complete(Instant now) {
        status = RefundStatus.COMPLETED;
        completedAt = now;
        nextAttemptAt = null;
    }

    public boolean awaitsSending() {
        return status == RefundStatus.REQUESTED && pspRefundId == null;
    }

    public UUID getId() {
        return id;
    }

    public UUID getPaymentId() {
        return paymentId;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public RefundStatus getStatus() {
        return status;
    }

    public String getReason() {
        return reason;
    }

    public String getPspRefundId() {
        return pspRefundId;
    }

    public int getAttempts() {
        return attempts;
    }

    public Instant getNextAttemptAt() {
        return nextAttemptAt;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getCompletedAt() {
        return completedAt;
    }
}
