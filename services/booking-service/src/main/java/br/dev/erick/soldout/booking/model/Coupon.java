package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import java.time.Instant;
import java.util.Locale;
import java.util.UUID;

/** A discount the organizer hands out for one event: a code, the share it takes off and how many orders may use it. */
@Entity
public class Coupon {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    private UUID eventId;
    private String code;
    private int percentOff;
    private int maxUses;
    private int used;
    private Instant createdAt;

    protected Coupon() {}

    public Coupon(UUID eventId, String code, int percentOff, int maxUses, Instant createdAt) {
        this.eventId = eventId;
        this.code = normalize(code);
        this.percentOff = percentOff;
        this.maxUses = maxUses;
        this.createdAt = createdAt;
    }

    /** Codes are kept in capitals without spaces around, so "esgotado10 " finds ESGOTADO10. */
    public static String normalize(String code) {
        return code.strip().toUpperCase(Locale.ROOT);
    }

    /** Every use taken: the next order has to go without it. */
    public boolean isUsedUp() {
        return used >= maxUses;
    }

    public UUID getId() {
        return id;
    }

    public UUID getEventId() {
        return eventId;
    }

    public String getCode() {
        return code;
    }

    public int getPercentOff() {
        return percentOff;
    }

    public int getMaxUses() {
        return maxUses;
    }

    public int getUsed() {
        return used;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
