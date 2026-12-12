package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.model.PriceBreakdown;
import br.dev.erick.soldout.booking.model.PricingContext;
import br.dev.erick.soldout.booking.service.pricing.PriceRule;
import java.util.List;
import org.springframework.stereotype.Service;

/** Runs the price rules in their @Order, starting from the sector price (RF12). */
@Service
public class PricingService {

    private final List<PriceRule> rules;

    public PricingService(List<PriceRule> rules) {
        this.rules = List.copyOf(rules);
    }

    public PriceBreakdown price(PricingContext context) {
        PriceBreakdown price = PriceBreakdown.of(context.basePrice());
        for (PriceRule rule : rules) {
            price = rule.apply(context, price);
        }
        return price;
    }
}
