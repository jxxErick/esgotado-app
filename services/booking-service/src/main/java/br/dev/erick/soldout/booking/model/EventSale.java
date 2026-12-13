package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import java.time.Instant;
import java.util.UUID;

/** The booking service's copy of a published event: what it needs to sell, without asking the catalog. */
@Entity
public class EventSale {

    /** The catalog's event id. */
    @Id
    private UUID id;

    private UUID organizerId;
    private String title;
    private String venueName;
    private String city;
    private Instant startsAt;
    private int maxSeatsPerOrder;
    private boolean waitingRoomEnabled;
    private int admissionBatchSize;
    private int admissionIntervalSeconds;

    protected EventSale() {}

    public EventSale(
            UUID id,
            UUID organizerId,
            String title,
            String venueName,
            String city,
            Instant startsAt,
            int maxSeatsPerOrder,
            boolean waitingRoomEnabled,
            int admissionBatchSize,
            int admissionIntervalSeconds) {
        this.id = id;
        this.organizerId = organizerId;
        this.title = title;
        this.venueName = venueName;
        this.city = city;
        this.startsAt = startsAt;
        this.maxSeatsPerOrder = maxSeatsPerOrder;
        this.waitingRoomEnabled = waitingRoomEnabled;
        this.admissionBatchSize = admissionBatchSize;
        this.admissionIntervalSeconds = admissionIntervalSeconds;
    }

    /** Once the show starts there is nothing left to sell. */
    public boolean isOverAt(Instant now) {
        return !now.isBefore(startsAt);
    }

    public UUID getId() {
        return id;
    }

    public boolean isOrganizedBy(UUID userId) {
        return organizerId.equals(userId);
    }

    public UUID getOrganizerId() {
        return organizerId;
    }

    public String getTitle() {
        return title;
    }

    public String getVenueName() {
        return venueName;
    }

    public String getCity() {
        return city;
    }

    public Instant getStartsAt() {
        return startsAt;
    }

    public int getMaxSeatsPerOrder() {
        return maxSeatsPerOrder;
    }

    public boolean isWaitingRoomEnabled() {
        return waitingRoomEnabled;
    }

    public int getAdmissionBatchSize() {
        return admissionBatchSize;
    }

    public int getAdmissionIntervalSeconds() {
        return admissionIntervalSeconds;
    }
}
