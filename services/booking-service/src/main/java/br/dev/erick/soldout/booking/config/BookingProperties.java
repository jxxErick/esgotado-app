package br.dev.erick.soldout.booking.config;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * Holds, orders and the live seat map (docs/02-design.md §5 and §7).
 *
 * @param seatLock which seat lock keeps a seat from going to two buyers
 * @param holdDuration how long held seats wait for the order (RF09)
 * @param expirationInterval pause between two rounds of the expiration job
 * @param expirationBatchSize most holds one round expires
 * @param streamTimeout how long a live map connection lasts before the browser reconnects
 * @param streamHeartbeat how often an idle live map connection gets a keep-alive, so proxies leave it open
 * @param serviceFeeRate share of each ticket price added as the service fee (RF12)
 */
@Validated
@ConfigurationProperties("soldout.booking")
public record BookingProperties(
        @NotNull SeatLock seatLock,
        @NotNull Duration holdDuration,
        @NotNull Duration expirationInterval,
        @Min(1) int expirationBatchSize,
        @NotNull Duration streamTimeout,
        @NotNull Duration streamHeartbeat,
        @NotNull @DecimalMin("0.0") @DecimalMax("1.0") BigDecimal serviceFeeRate) {

    /** The two implementations of SeatLockStrategy (ADR 0004). */
    public enum SeatLock {
        POSTGRES,
        REDIS
    }
}
