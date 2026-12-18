package br.dev.erick.soldout.booking.config;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PositiveOrZero;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * How many API requests this instance runs at once, and how many it lets wait (docs/02-design.md §14).
 *
 * @param maxConcurrent requests running at once; the others wait at the door, in order of arrival
 * @param maxWaiting requests waiting at the door at most; with the line full, the next one gets a 503 with Retry-After
 *     at once
 * @param maxWait the longest a request waits at the door before it gets a 503 with Retry-After
 */
@Validated
@ConfigurationProperties("soldout.request-limit")
public record RequestLimitProperties(
        @Min(1) int maxConcurrent,
        @PositiveOrZero int maxWaiting,
        @NotNull Duration maxWait) {}
