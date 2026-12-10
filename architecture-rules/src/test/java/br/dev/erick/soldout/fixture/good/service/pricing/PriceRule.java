package br.dev.erick.soldout.fixture.good.service.pricing;

import java.math.BigDecimal;

public interface PriceRule {

    BigDecimal apply(BigDecimal price);
}
