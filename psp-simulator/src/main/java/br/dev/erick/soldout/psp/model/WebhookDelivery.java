package br.dev.erick.soldout.psp.model;

import java.time.Instant;
import java.util.UUID;

/**
 * A webhook on its way to the merchant. The event id stays the same on every retry, so the merchant can drop repeats;
 * only the delivery job touches the attempts.
 */
public class WebhookDelivery {

    private final UUID eventId;
    private final String body;

    /** The trace that caused the event: the call to the merchant joins it (docs/02-design.md §12). */
    private final String traceparent;

    private int failedAttempts;
    private Instant nextAttemptAt;

    public WebhookDelivery(UUID eventId, String body, String traceparent, Instant firstAttemptAt) {
        this.eventId = eventId;
        this.body = body;
        this.traceparent = traceparent;
        this.nextAttemptAt = firstAttemptAt;
    }

    public boolean isDueAt(Instant now) {
        return !now.isBefore(nextAttemptAt);
    }

    public void failed(Instant retryAt) {
        failedAttempts++;
        nextAttemptAt = retryAt;
    }

    public UUID getEventId() {
        return eventId;
    }

    public String getBody() {
        return body;
    }

    public String getTraceparent() {
        return traceparent;
    }

    public int getFailedAttempts() {
        return failedAttempts;
    }

    public Instant getNextAttemptAt() {
        return nextAttemptAt;
    }
}
