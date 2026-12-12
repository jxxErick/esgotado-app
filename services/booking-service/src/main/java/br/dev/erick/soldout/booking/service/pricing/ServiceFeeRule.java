package br.dev.erick.soldout.booking.service.pricing;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.model.PriceBreakdown;
import br.dev.erick.soldout.booking.model.PricingContext;
import java.math.BigDecimal;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;

/** The service fee: a share of what the ticket costs after the discounts (soldout.booking.service-fee-rate). */
@Component
@Order(20)
public class ServiceFeeRule implements PriceRule {

    private final BigDecimal rate;

    public ServiceFeeRule(BookingProperties properties) {
        this.rate = properties.serviceFeeRate();
    }

    @Override
    public PriceBreakdown apply(PricingContext context, PriceBreakdown current) {
        return current.withServiceFee(
                current.serviceFee().add(current.unitPrice().multiply(rate)));
    }
}
