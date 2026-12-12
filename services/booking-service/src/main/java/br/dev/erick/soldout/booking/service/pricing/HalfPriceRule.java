package br.dev.erick.soldout.booking.service.pricing;

import br.dev.erick.soldout.booking.model.PriceBreakdown;
import br.dev.erick.soldout.booking.model.PricingContext;
import br.dev.erick.soldout.booking.model.TicketType;
import java.math.BigDecimal;
import java.math.RoundingMode;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;

/** Meia-entrada: half of the ticket price, rounded to the cent. Comes before the fee, which is charged on top of it. */
@Component
@Order(10)
public class HalfPriceRule implements PriceRule {

    private static final BigDecimal TWO = BigDecimal.valueOf(2);

    @Override
    public PriceBreakdown apply(PricingContext context, PriceBreakdown current) {
        if (context.ticketType() != TicketType.HALF) {
            return current;
        }
        return current.withUnitPrice(current.unitPrice().divide(TWO, 2, RoundingMode.HALF_UP));
    }
}
