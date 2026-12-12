package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import java.math.BigDecimal;
import java.util.UUID;

/** One seat of an order, with the price it had when the order was placed. */
@Entity
public class OrderItem {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "order_id")
    private CustomerOrder order;

    /** Order in the seat map. */
    private int position;

    private UUID seatId;
    private String sectorName;
    private String rowLabel;
    private int number;

    @Enumerated(EnumType.STRING)
    private TicketType ticketType;

    private BigDecimal unitPrice;
    private BigDecimal serviceFee;

    protected OrderItem() {}

    OrderItem(CustomerOrder order, int position, PricedSeat pricedSeat) {
        EventSeat seat = pricedSeat.seat();
        this.order = order;
        this.position = position;
        this.seatId = seat.getSeatId();
        this.sectorName = seat.getSectorName();
        this.rowLabel = seat.getRowLabel();
        this.number = seat.getNumber();
        this.ticketType = pricedSeat.ticketType();
        this.unitPrice = pricedSeat.price().unitPrice();
        this.serviceFee = pricedSeat.price().serviceFee();
    }

    public BigDecimal total() {
        return unitPrice.add(serviceFee);
    }

    public UUID getId() {
        return id;
    }

    public int getPosition() {
        return position;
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

    public BigDecimal getUnitPrice() {
        return unitPrice;
    }

    public BigDecimal getServiceFee() {
        return serviceFee;
    }
}
