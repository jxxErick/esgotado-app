package br.dev.erick.soldout.payment.model;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import java.time.Instant;
import java.util.UUID;

/** A webhook event already applied; saved with insert-or-nothing, so a repeat finds it (RF19). */
@Entity
public class WebhookReceipt {

    @Id
    private UUID eventId;

    private String chargeId;
    private String type;
    private Instant receivedAt;

    protected WebhookReceipt() {}

    public UUID getEventId() {
        return eventId;
    }

    public String getChargeId() {
        return chargeId;
    }

    public String getType() {
        return type;
    }

    public Instant getReceivedAt() {
        return receivedAt;
    }
}
