package br.dev.erick.soldout.booking.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

/**
 * A new coupon: the code buyers type, the share it takes off each ticket and how many orders may use it. Up to 90%
 * off, so an order always has something to pay.
 */
public record CreateCouponRequest(
        @NotBlank
        @Pattern(regexp = "\\s*[A-Za-z0-9]{3,20}\\s*", message = "use de 3 a 20 letras ou números, sem espaço")
        String code,

        @NotNull @Min(1) @Max(90) Integer percentOff,
        @NotNull @Min(1) @Max(10_000) Integer maxUses) {}
