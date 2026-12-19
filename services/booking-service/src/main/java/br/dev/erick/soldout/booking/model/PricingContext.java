package br.dev.erick.soldout.booking.model;

import java.math.BigDecimal;

/**
 * What the price rules know about one seat of the order: its sector price, the ticket type chosen and the share the
 * buyer's coupon takes off (0 without a coupon).
 */
public record PricingContext(BigDecimal basePrice, TicketType ticketType, int couponPercentOff) {

    /** A seat priced without a coupon. */
    public PricingContext(BigDecimal basePrice, TicketType ticketType) {
        this(basePrice, ticketType, 0);
    }
}
