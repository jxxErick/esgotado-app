package br.dev.erick.soldout.booking.model;

import br.dev.erick.soldout.booking.exception.ConflictException;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Version;
import java.time.Instant;
import java.util.UUID;

/** Seats a customer keeps for a few minutes while closing the order (RF09, RF10). */
@Entity
public class Hold {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    private UUID eventId;
    private UUID customerId;

    /** The client's Idempotency-Key: sending the same request again returns this hold. */
    private String idempotencyKey;

    @Enumerated(EnumType.STRING)
    private HoldStatus status;

    private Instant expiresAt;
    private Instant createdAt;
    private Instant endedAt;

    @Version
    private long version;

    protected Hold() {}

    private Hold(UUID eventId, UUID customerId, String idempotencyKey, Instant expiresAt, Instant createdAt) {
        this.eventId = eventId;
        this.customerId = customerId;
        this.idempotencyKey = idempotencyKey;
        this.expiresAt = expiresAt;
        this.createdAt = createdAt;
        this.status = HoldStatus.ACTIVE;
    }

    public static Hold start(UUID eventId, UUID customerId, String idempotencyKey, Instant now, Instant expiresAt) {
        return new Hold(eventId, customerId, idempotencyKey, expiresAt, now);
    }

    /** The customer lets go of the seats before ordering. */
    public void release(Instant now) {
        end(HoldStatus.RELEASED, now, "Essa reserva já foi encerrada.");
    }

    /** The order was paid: the seats now belong to it (RF15). */
    public void convert(Instant now) {
        end(HoldStatus.CONVERTED, now, "Essa reserva já foi encerrada.");
    }

    /** Time ran out; the expiration job, or the customer's next hold, ends it. */
    public void expire(Instant now) {
        end(HoldStatus.EXPIRED, now, "Essa reserva já foi encerrada.");
    }

    public boolean isActive() {
        return status == HoldStatus.ACTIVE;
    }

    public boolean isExpiredAt(Instant now) {
        return !now.isBefore(expiresAt);
    }

    public boolean isOwnedBy(UUID userId) {
        return customerId.equals(userId);
    }

    private void end(HoldStatus newStatus, Instant now, String detail) {
        if (!isActive()) {
            throw new ConflictException(detail);
        }
        status = newStatus;
        endedAt = now;
    }

    public UUID getId() {
        return id;
    }

    public UUID getEventId() {
        return eventId;
    }

    public UUID getCustomerId() {
        return customerId;
    }

    public String getIdempotencyKey() {
        return idempotencyKey;
    }

    public HoldStatus getStatus() {
        return status;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getEndedAt() {
        return endedAt;
    }
}
