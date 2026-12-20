package br.dev.erick.soldout.booking.model;

import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

class CouponTest {

    @Test
    void keepsTheCodeInCapitalsWithNoUseTaken() {
        Coupon coupon = new Coupon(EVENT_ID, " natal25 ", 25, 3, NOW);

        assertThat(coupon.getCode()).isEqualTo("NATAL25");
        assertThat(coupon.getEventId()).isEqualTo(EVENT_ID);
        assertThat(coupon.getPercentOff()).isEqualTo(25);
        assertThat(coupon.getMaxUses()).isEqualTo(3);
        assertThat(coupon.getUsed()).isZero();
        assertThat(coupon.getCreatedAt()).isEqualTo(NOW);
    }

    @Test
    void findsTheCodeTheWayABuyerTypesIt() {
        assertThat(Coupon.normalize("\tesgotado10 ")).isEqualTo("ESGOTADO10");
    }

    @Test
    void isUsedUpOnceTheLastUseIsTaken() {
        Coupon coupon = new Coupon(EVENT_ID, "NATAL25", 25, 3, NOW);

        assertThat(withUses(coupon, 2).isUsedUp()).isFalse();
        assertThat(withUses(coupon, 3).isUsedUp()).isTrue();
        assertThat(coupon.getUsed()).isEqualTo(3);
    }

    /** What the conditional UPDATE leaves on the row (CouponRepository#takeUse). */
    private static Coupon withUses(Coupon coupon, int used) {
        ReflectionTestUtils.setField(coupon, "used", used);
        return coupon;
    }
}
