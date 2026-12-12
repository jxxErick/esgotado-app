package br.dev.erick.soldout.booking.service.pricing;

import br.dev.erick.soldout.booking.model.PriceBreakdown;
import br.dev.erick.soldout.booking.model.PricingContext;

/**
 * One step of the price chain (docs/04-code-standards.md §3). The rules run in @Order, each one on top of the price the
 * previous ones built: a new rule is a new class, and nothing else changes.
 */
public interface PriceRule {

    PriceBreakdown apply(PricingContext context, PriceBreakdown current);
}
