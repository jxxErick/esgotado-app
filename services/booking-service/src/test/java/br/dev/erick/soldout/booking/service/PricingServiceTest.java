package br.dev.erick.soldout.booking.service;

import static org.assertj.core.api.Assertions.assertThat;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.model.PriceBreakdown;
import br.dev.erick.soldout.booking.model.PricingContext;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.service.pricing.CouponRule;
import br.dev.erick.soldout.booking.service.pricing.HalfPriceRule;
import br.dev.erick.soldout.booking.service.pricing.ServiceFeeRule;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.Test;

class PricingServiceTest {

    private final BookingProperties properties = new BookingProperties(
            BookingProperties.SeatLock.POSTGRES,
            Duration.ofMinutes(10),
            Duration.ofSeconds(5),
            200,
            Duration.ofMinutes(30),
            Duration.ofSeconds(15),
            new BigDecimal("0.10"));
    private final PricingService pricing =
            new PricingService(List.of(new HalfPriceRule(), new CouponRule(), new ServiceFeeRule(properties)));

    @Test
    void anInteiraPaysThePriceAndTheFee() {
        PriceBreakdown price = pricing.price(new PricingContext(new BigDecimal("180.00"), TicketType.FULL));

        assertThat(price).isEqualTo(new PriceBreakdown(new BigDecimal("180.00"), new BigDecimal("18.00")));
        assertThat(price.total()).isEqualByComparingTo("198.00");
    }

    @Test
    void aMeiaPaysHalfAndTheFeeOnTheHalf() {
        PriceBreakdown price = pricing.price(new PricingContext(new BigDecimal("180.00"), TicketType.HALF));

        assertThat(price.unitPrice()).isEqualByComparingTo("90.00");
        assertThat(price.serviceFee()).isEqualByComparingTo("9.00");
    }

    @Test
    void roundsEachStepToTheCent() {
        PriceBreakdown price = pricing.price(new PricingContext(new BigDecimal("45.55"), TicketType.HALF));

        // 22.775 rounds up to 22.78; 10% of it is 2.278, which rounds to 2.28
        assertThat(price).isEqualTo(new PriceBreakdown(new BigDecimal("22.78"), new BigDecimal("2.28")));
    }

    @Test
    void aCouponTakesItsShareOffTheTicketAndTheFeeIsChargedOnWhatIsLeft() {
        PriceBreakdown price = pricing.price(new PricingContext(new BigDecimal("180.00"), TicketType.FULL, 10));

        assertThat(price).isEqualTo(new PriceBreakdown(new BigDecimal("162.00"), new BigDecimal("16.20")));
    }

    @Test
    void aCouponOnAMeiaTakesItsShareOffTheHalf() {
        PriceBreakdown price = pricing.price(new PricingContext(new BigDecimal("180.00"), TicketType.HALF, 15));

        assertThat(price).isEqualTo(new PriceBreakdown(new BigDecimal("76.50"), new BigDecimal("7.65")));
    }

    @Test
    void roundsTheCouponToTheCentToo() {
        PriceBreakdown price = pricing.price(new PricingContext(new BigDecimal("45.55"), TicketType.HALF, 15));

        // 22.78 less 15% is 19.363, which rounds to 19.36; 10% of it is 1.936, which rounds to 1.94
        assertThat(price).isEqualTo(new PriceBreakdown(new BigDecimal("19.36"), new BigDecimal("1.94")));
    }

    @Test
    void theOrderOfTheRulesIsTheirOrderAnnotation() {
        PricingService reversed = new PricingService(List.of(new ServiceFeeRule(properties), new HalfPriceRule()));

        // Fee first would charge it on the full price: the @Order is what puts the discount first
        assertThat(reversed.price(new PricingContext(new BigDecimal("180.00"), TicketType.HALF))
                        .serviceFee())
                .isEqualByComparingTo("18.00");
    }
}
