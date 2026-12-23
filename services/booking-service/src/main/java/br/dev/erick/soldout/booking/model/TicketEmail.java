package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Version;
import java.time.Instant;
import java.util.UUID;

/**
 * The e-mail with the tickets of a paid order, in line until the mail server takes it or the attempts run out (RF31).
 * It keeps neither the address nor the text: both come from the order when it is time to send. The version starts
 * empty, which tells Spring Data the e-mail is new.
 */
@Entity
public class TicketEmail {

    @Id
    private UUID orderId;

    @Enumerated(EnumType.STRING)
    private TicketEmailStatus status;

    /** Only the ones that failed. */
    private int attempts;

    /** When the job may take it; null once there is nothing left to do. */
    private Instant nextAttemptAt;

    /** The purchase's trace, so sending the e-mail joins it. */
    private String traceparent;

    private Instant createdAt;
    private Instant sentAt;

    @Version
    private Long version;

    protected TicketEmail() {}

    private TicketEmail(UUID orderId, String traceparent, Instant now) {
        this.orderId = orderId;
        this.status = TicketEmailStatus.QUEUED;
        this.nextAttemptAt = now;
        this.traceparent = traceparent;
        this.createdAt = now;
    }

    public static TicketEmail queue(UUID orderId, String traceparent, Instant now) {
        return new TicketEmail(orderId, traceparent, now);
    }

    /** One instance is sending it: until then, the other leaves it alone. */
    public void claimUntil(Instant until) {
        nextAttemptAt = until;
    }

    public void markSent(Instant now) {
        status = TicketEmailStatus.SENT;
        sentAt = now;
        nextAttemptAt = null;
    }

    public void sendFailed(Instant retryAt) {
        attempts++;
        nextAttemptAt = retryAt;
    }

    /** The last attempt failed too. */
    public void giveUp() {
        attempts++;
        status = TicketEmailStatus.GAVE_UP;
        nextAttemptAt = null;
    }

    public UUID getOrderId() {
        return orderId;
    }

    public TicketEmailStatus getStatus() {
        return status;
    }

    public int getAttempts() {
        return attempts;
    }

    public Instant getNextAttemptAt() {
        return nextAttemptAt;
    }

    public String getTraceparent() {
        return traceparent;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getSentAt() {
        return sentAt;
    }
}
