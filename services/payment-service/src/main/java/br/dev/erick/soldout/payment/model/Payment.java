package br.dev.erick.soldout.payment.model;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Version;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * The payment of one order. The bank is called outside any transaction; this row records what came of it, and the
 * webhooks move it on. Only valid transitions apply, so a late or repeated webhook changes nothing (RF19).
 */
@Entity
public class Payment {

    /** Known before the row exists: it is the Idempotency-Key of the charge. */
    @Id
    private UUID id;

    private UUID orderId;
    private UUID customerId;
    private BigDecimal amount;

    @Enumerated(EnumType.STRING)
    private PaymentMethod method;

    @Enumerated(EnumType.STRING)
    private PaymentStatus status;

    private String pspChargeId;
    private String pixCopyPaste;

    /** Failed attempts to create the charge; the next one waits longer (RF20). */
    private int attempts;

    /** When the retry job may try the charge again; also keeps it away while one attempt is in flight. */
    private Instant nextAttemptAt;

    private Instant expiresAt;

    /** The trace of the order that asked for the payment: a charge retried by the job joins it (docs/02-design.md §12). */
    private String traceparent;

    private Instant createdAt;
    private Instant updatedAt;
    private Instant approvedAt;

    /** Null until saved, which is how Spring Data tells a new payment from one to merge. */
    @Version
    private Long version;

    protected Payment() {}

    private Payment(
            UUID orderId,
            UUID customerId,
            BigDecimal amount,
            PaymentMethod method,
            Instant expiresAt,
            Instant now,
            Instant firstAttemptAt) {
        this.id = UUID.randomUUID();
        this.orderId = orderId;
        this.customerId = customerId;
        this.amount = amount;
        this.method = method;
        this.expiresAt = expiresAt;
        this.status = PaymentStatus.PENDING;
        this.createdAt = now;
        this.updatedAt = now;
        this.nextAttemptAt = firstAttemptAt;
    }

    /** firstAttemptAt keeps the retry job away while the first attempt runs right after this commits. */
    public static Payment register(
            UUID orderId,
            UUID customerId,
            BigDecimal amount,
            PaymentMethod method,
            Instant expiresAt,
            Instant now,
            Instant firstAttemptAt) {
        return new Payment(orderId, customerId, amount, method, expiresAt, now, firstAttemptAt);
    }

    public void keepTrace(String traceparent) {
        this.traceparent = traceparent;
    }

    /**
     * The bank created the charge. A webhook may have got here first and moved the payment on; that stays. Returns
     * false when the payment no longer wants the charge (it was cancelled or expired meanwhile), so the caller cancels
     * it at the bank.
     */
    public boolean recordCharge(CreatedCharge charge, Instant now) {
        if (pspChargeId == null) {
            pspChargeId = charge.chargeId();
            pixCopyPaste = charge.pixCopyPaste();
        }
        nextAttemptAt = null;
        // Only a PENDING payment moves on: one a webhook already moved stays where it is
        moveTo(PaymentStatus.AWAITING_PAYMENT, now);
        return status != PaymentStatus.CANCELLED && status != PaymentStatus.EXPIRED;
    }

    public void chargeFailed(Instant now, Instant retryAt) {
        attempts++;
        nextAttemptAt = retryAt;
        updatedAt = now;
    }

    /** The retry job takes this charge for one attempt; no other instance picks it up until then. */
    public void claimUntil(Instant until) {
        nextAttemptAt = until;
    }

    public boolean approve(String chargeId, Instant now) {
        if (!moveTo(PaymentStatus.APPROVED, now)) {
            return false;
        }
        if (pspChargeId == null) {
            pspChargeId = chargeId;
        }
        approvedAt = now;
        nextAttemptAt = null;
        return true;
    }

    public boolean decline(Instant now) {
        return moveTo(PaymentStatus.DECLINED, now);
    }

    public boolean cancel(Instant now) {
        return endUnpaid(PaymentStatus.CANCELLED, now);
    }

    public boolean expire(Instant now) {
        return endUnpaid(PaymentStatus.EXPIRED, now);
    }

    public boolean markRefunded(Instant now) {
        return moveTo(PaymentStatus.REFUNDED, now);
    }

    /** Still without a charge at the bank: what the retry job works on. Recording a charge takes it out of PENDING. */
    public boolean awaitsCharge() {
        return status == PaymentStatus.PENDING;
    }

    public boolean isApproved() {
        return status == PaymentStatus.APPROVED;
    }

    public boolean isPastDueAt(Instant now) {
        return !now.isBefore(expiresAt);
    }

    public boolean isOwnedBy(UUID userId) {
        return customerId.equals(userId);
    }

    private boolean moveTo(PaymentStatus next, Instant now) {
        if (!status.canMoveTo(next)) {
            return false;
        }
        status = next;
        updatedAt = now;
        return true;
    }

    /** Cancelled or expired: no more attempts to create the charge. */
    private boolean endUnpaid(PaymentStatus next, Instant now) {
        if (!moveTo(next, now)) {
            return false;
        }
        nextAttemptAt = null;
        return true;
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrderId() {
        return orderId;
    }

    public UUID getCustomerId() {
        return customerId;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public PaymentMethod getMethod() {
        return method;
    }

    public PaymentStatus getStatus() {
        return status;
    }

    public String getPspChargeId() {
        return pspChargeId;
    }

    public String getPixCopyPaste() {
        return pixCopyPaste;
    }

    public int getAttempts() {
        return attempts;
    }

    public Instant getNextAttemptAt() {
        return nextAttemptAt;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public String getTraceparent() {
        return traceparent;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public Instant getApprovedAt() {
        return approvedAt;
    }
}
