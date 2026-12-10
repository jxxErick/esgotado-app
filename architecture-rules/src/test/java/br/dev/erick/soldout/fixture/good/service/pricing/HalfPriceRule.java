package br.dev.erick.soldout.fixture.good.service.pricing;

import java.math.BigDecimal;
import java.math.RoundingMode;
import org.springframework.stereotype.Component;

@Component
public class HalfPriceRule implements PriceRule {

    @Override
    public BigDecimal apply(BigDecimal price) {
        return price.divide(BigDecimal.TWO, 2, RoundingMode.HALF_UP);
    }
}
