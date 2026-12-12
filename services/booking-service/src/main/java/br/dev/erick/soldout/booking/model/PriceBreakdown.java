package br.dev.erick.soldout.booking.model;

import java.math.BigDecimal;
import java.math.RoundingMode;

/** The price of one ticket as the rules build it: what the ticket costs, plus the service fee. Always in cents. */
public record PriceBreakdown(BigDecimal unitPrice, BigDecimal serviceFee) {

    public PriceBreakdown {
        unitPrice = cents(unitPrice);
        serviceFee = cents(serviceFee);
    }

    /** Where the chain starts: the sector price and no fee. */
    public static PriceBreakdown of(BigDecimal basePrice) {
        return new PriceBreakdown(basePrice, BigDecimal.ZERO);
    }

    public PriceBreakdown withUnitPrice(BigDecimal newUnitPrice) {
        return new PriceBreakdown(newUnitPrice, serviceFee);
    }

    public PriceBreakdown withServiceFee(BigDecimal newServiceFee) {
        return new PriceBreakdown(unitPrice, newServiceFee);
    }

    public BigDecimal total() {
        return unitPrice.add(serviceFee);
    }

    private static BigDecimal cents(BigDecimal amount) {
        return amount.setScale(2, RoundingMode.HALF_UP);
    }
}
