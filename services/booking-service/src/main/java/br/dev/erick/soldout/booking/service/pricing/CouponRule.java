package br.dev.erick.soldout.booking.service.pricing;

import br.dev.erick.soldout.booking.model.PriceBreakdown;
import br.dev.erick.soldout.booking.model.PricingContext;
import java.math.BigDecimal;
import java.math.RoundingMode;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;

/**
 * The buyer's coupon: its share off the ticket, rounded to the cent. Comes after the meia, so it is a share of what the
 * ticket costs, and before the fee, which is charged on what is left. Without a coupon (0%) the buyer pays the whole
 * share, and the price stays as it was.
 */
@Component
@Order(15)
public class CouponRule implements PriceRule {

    private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);

    @Override
    public PriceBreakdown apply(PricingContext context, PriceBreakdown current) {
        BigDecimal paidShare = BigDecimal.valueOf(100L - context.couponPercentOff());
        return current.withUnitPrice(current.unitPrice().multiply(paidShare).divide(HUNDRED, 2, RoundingMode.HALF_UP));
    }
}
