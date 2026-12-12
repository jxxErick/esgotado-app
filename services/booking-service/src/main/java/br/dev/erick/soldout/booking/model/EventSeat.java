package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Version;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * One seat of one sale, with its price and status. Holding and freeing seats happen in conditional UPDATEs (see
 * EventSeatRepository), never by loading and saving this entity, so two buyers can never both win.
 */
@Entity
public class EventSeat {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    private UUID eventId;

    /** The catalog's seat id: what buyers and messages refer to. */
    private UUID seatId;

    private UUID sectorId;
    private String sectorName;
    private String rowLabel;
    private int number;
    private BigDecimal price;

    /** Order in the seat map, as the catalog published it. */
    private int position;

    @Enumerated(EnumType.STRING)
    private SeatStatus status;

    private UUID holdId;

    @Version
    private long version;

    private Instant updatedAt;

    protected EventSeat() {}

    public EventSeat(
            UUID eventId,
            UUID seatId,
            UUID sectorId,
            String sectorName,
            String rowLabel,
            int number,
            BigDecimal price,
            int position,
            Instant now) {
        this.eventId = eventId;
        this.seatId = seatId;
        this.sectorId = sectorId;
        this.sectorName = sectorName;
        this.rowLabel = rowLabel;
        this.number = number;
        this.price = price;
        this.position = position;
        this.status = SeatStatus.AVAILABLE;
        this.updatedAt = now;
    }

    public UUID getId() {
        return id;
    }

    public UUID getEventId() {
        return eventId;
    }

    public UUID getSeatId() {
        return seatId;
    }

    public UUID getSectorId() {
        return sectorId;
    }

    public String getSectorName() {
        return sectorName;
    }

    public String getRowLabel() {
        return rowLabel;
    }

    public int getNumber() {
        return number;
    }

    public BigDecimal getPrice() {
        return price;
    }

    public int getPosition() {
        return position;
    }

    public SeatStatus getStatus() {
        return status;
    }

    public UUID getHoldId() {
        return holdId;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
