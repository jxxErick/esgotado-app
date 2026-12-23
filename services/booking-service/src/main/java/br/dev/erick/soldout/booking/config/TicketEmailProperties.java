package br.dev.erick.soldout.booking.config;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.net.URI;
import java.time.Duration;
import java.time.ZoneId;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * The e-mail with the tickets of a paid order (docs/02-design.md §7.7).
 *
 * @param from who the e-mail comes from, such as "Esgotado <ingressos@example.com>"
 * @param siteUrl the site's address, for the link to "Meus ingressos"
 * @param zone the time zone the show's time is written in
 * @param sendInterval pause between two rounds of the job
 * @param batchSize most e-mails one round sends
 * @param claimDuration how long a round keeps the other instance away from its e-mails
 * @param firstRetry pause after the first failure; it doubles after each one
 * @param maxRetry longest pause between two attempts
 * @param maxAttempts failures until nobody tries again
 */
@Validated
@ConfigurationProperties("soldout.ticket-email")
public record TicketEmailProperties(
        @NotBlank String from,
        @NotNull URI siteUrl,
        @NotNull ZoneId zone,
        @NotNull Duration sendInterval,
        @Min(1) int batchSize,
        @NotNull Duration claimDuration,
        @NotNull Duration firstRetry,
        @NotNull Duration maxRetry,
        @Min(1) int maxAttempts) {}
