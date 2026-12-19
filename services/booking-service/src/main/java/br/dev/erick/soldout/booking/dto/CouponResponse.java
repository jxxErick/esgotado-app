package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.Coupon;
import java.time.Instant;

/** A coupon as its organizer follows it: how many of its uses the orders have taken. */
public record CouponResponse(String code, int percentOff, int maxUses, int used, Instant createdAt) {

    public static CouponResponse of(Coupon coupon) {
        return new CouponResponse(
                coupon.getCode(), coupon.getPercentOff(), coupon.getMaxUses(), coupon.getUsed(), coupon.getCreatedAt());
    }
}
