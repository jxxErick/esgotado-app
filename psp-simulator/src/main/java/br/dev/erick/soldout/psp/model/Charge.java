package br.dev.erick.soldout.psp.model;

import br.dev.erick.soldout.psp.exception.ChargeAlreadyPaidException;
import br.dev.erick.soldout.psp.exception.ConflictException;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * A charge at the fake bank. It lives in memory and the app, the jobs and the merchant touch it at the same time, so
 * every change and every read of what changes is synchronized.
 */
public class Charge {

    private final UUID id;
    private final String reference;
    private final ChargeMethod method;
    private final BigDecimal amount;
    /** Only Pix charges have a code and a due time; the bank answers card charges by itself. */
    private final String pixCopyPaste;

    private final Instant createdAt;
    private final Instant expiresAt;
    private ChargeStatus status = ChargeStatus.PENDING;
    private Instant paidAt;
    private Instant endedAt;
    private ChargeRefund refund;

    /** The trace that created the charge: the card job and the expiry answer later, and their webhooks join it. */
    private String traceparent;

    private Charge(
            UUID id,
            String reference,
            ChargeMethod method,
            BigDecimal amount,
            String pixCopyPaste,
            Instant createdAt,
            Instant expiresAt) {
        this.id = id;
        this.reference = reference;
        this.method = method;
        this.amount = amount;
        this.pixCopyPaste = pixCopyPaste;
        this.createdAt = createdAt;
        this.expiresAt = expiresAt;
    }

    public static Charge pix(
            UUID id, String reference, BigDecimal amount, PixCopyPaste code, Instant now, Instant expiresAt) {
        return new Charge(id, reference, ChargeMethod.PIX, amount, code.value(), now, expiresAt);
    }

    public static Charge card(UUID id, String reference, BigDecimal amount, Instant now) {
        return new Charge(id, reference, ChargeMethod.CARD, amount, null, now, null);
    }

    public void keepTrace(String traceparent) {
        this.traceparent = traceparent;
    }

    /** The payer confirms the Pix in the bank's app. */
    public synchronized void pay(Instant now) {
        if (method == ChargeMethod.CARD) {
            throw new ConflictException("Cobrança de cartão é respondida pelo próprio banco.");
        }
        requireOpenAt(now);
        status = ChargeStatus.PAID;
        paidAt = now;
    }

    /** The bank approves a card charge; false if it closed in the meantime. */
    public synchronized boolean approve(Instant now) {
        if (method != ChargeMethod.CARD || status != ChargeStatus.PENDING) {
            return false;
        }
        status = ChargeStatus.PAID;
        paidAt = now;
        return true;
    }

    /** The bank declines a card charge; false if it closed in the meantime. */
    public synchronized boolean decline(Instant now) {
        if (method != ChargeMethod.CARD || status != ChargeStatus.PENDING) {
            return false;
        }
        return close(ChargeStatus.DECLINED, now);
    }

    /** The merchant gives up on the charge; false if it was already closed. A paid charge needs a refund instead. */
    public synchronized boolean cancel(Instant now) {
        if (status == ChargeStatus.PAID || status == ChargeStatus.REFUNDED) {
            throw new ChargeAlreadyPaidException();
        }
        return status == ChargeStatus.PENDING && close(ChargeStatus.CANCELLED, now);
    }

    /** A Pix charge nobody paid in time; false while it is still open or once it closed some other way. */
    public synchronized boolean expire(Instant now) {
        return status == ChargeStatus.PENDING && isPastDueAt(now) && close(ChargeStatus.EXPIRED, now);
    }

    /**
     * Gives the whole amount back. True on the first refund; false when the same Idempotency-Key asks again, which
     * changes nothing.
     */
    public synchronized boolean refund(String idempotencyKey, UUID refundId, Instant now) {
        if (refund != null) {
            if (refund.idempotencyKey().equals(idempotencyKey)) {
                return false;
            }
            throw new ConflictException("Essa cobrança já foi estornada.");
        }
        if (status != ChargeStatus.PAID) {
            throw new ConflictException("Só dá para estornar uma cobrança paga.");
        }
        refund = new ChargeRefund(refundId, idempotencyKey, amount, now);
        return close(ChargeStatus.REFUNDED, now);
    }

    private void requireOpenAt(Instant now) {
        switch (status) {
            case PENDING -> {
                if (isPastDueAt(now)) {
                    throw new ConflictException("Essa cobrança venceu.");
                }
            }
            case PAID, REFUNDED -> throw new ChargeAlreadyPaidException();
            case CANCELLED -> throw new ConflictException("Essa cobrança foi cancelada.");
            case EXPIRED -> throw new ConflictException("Essa cobrança venceu.");
            case DECLINED -> throw new ConflictException("Essa cobrança foi recusada.");
        }
    }

    private boolean isPastDueAt(Instant now) {
        return expiresAt != null && !now.isBefore(expiresAt);
    }

    private boolean close(ChargeStatus newStatus, Instant now) {
        status = newStatus;
        endedAt = now;
        return true;
    }

    public UUID getId() {
        return id;
    }

    public String getReference() {
        return reference;
    }

    public ChargeMethod getMethod() {
        return method;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public String getPixCopyPaste() {
        return pixCopyPaste;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public synchronized ChargeStatus getStatus() {
        return status;
    }

    public synchronized Instant getPaidAt() {
        return paidAt;
    }

    public synchronized Instant getEndedAt() {
        return endedAt;
    }

    public synchronized ChargeRefund getRefund() {
        return refund;
    }

    public String getTraceparent() {
        return traceparent;
    }
}
