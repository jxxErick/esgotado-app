package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Version;
import java.time.Instant;
import java.util.UUID;

/**
 * One seat of a confirmed order (RF15, RF21). The id is chosen before saving because the signed code carries it; the
 * version starts empty, which tells Spring Data the ticket is new.
 */
@Entity
public class Ticket {

    @Id
    private UUID id;

    private UUID orderId;
    private UUID eventId;
    private UUID customerId;
    private UUID seatId;
    private String sectorName;
    private String rowLabel;
    private int number;

    @Enumerated(EnumType.STRING)
    private TicketType ticketType;

    /** What the QR carries: the claims and their signature. */
    private String code;

    @Enumerated(EnumType.STRING)
    private TicketStatus status;

    private Instant issuedAt;
    private Instant checkedInAt;
    private String checkedInGate;

    @Version
    private Long version;

    protected Ticket() {}

    private Ticket(UUID id, CustomerOrder order, OrderItem item, String code, Instant now) {
        this.id = id;
        this.orderId = order.getId();
        this.eventId = order.getEventId();
        this.customerId = order.getCustomerId();
        this.seatId = item.getSeatId();
        this.sectorName = item.getSectorName();
        this.rowLabel = item.getRowLabel();
        this.number = item.getNumber();
        this.ticketType = item.getTicketType();
        this.code = code;
        this.status = TicketStatus.VALID;
        this.issuedAt = now;
    }

    public static Ticket issue(UUID ticketId, CustomerOrder order, OrderItem item, String code, Instant now) {
        return new Ticket(ticketId, order, item, code, now);
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrderId() {
        return orderId;
    }

    public UUID getEventId() {
        return eventId;
    }

    public UUID getCustomerId() {
        return customerId;
    }

    public UUID getSeatId() {
        return seatId;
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

    public TicketType getTicketType() {
        return ticketType;
    }

    public String getCode() {
        return code;
    }

    public TicketStatus getStatus() {
        return status;
    }

    public Instant getIssuedAt() {
        return issuedAt;
    }

    public Instant getCheckedInAt() {
        return checkedInAt;
    }

    public String getCheckedInGate() {
        return checkedInGate;
    }
}
