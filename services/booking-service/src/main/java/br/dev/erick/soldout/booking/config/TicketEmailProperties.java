package br.dev.erick.soldout.booking.config;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.net.URI;
import java.time.ZoneId;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * The e-mail with the tickets of a paid order (docs/02-design.md §7.7).
 *
 * @param from who the e-mail comes from, such as "Esgotado <ingressos@example.com>"
 * @param siteUrl the site's address, for the link to "Meus ingressos"
 * @param zone the time zone the show's time is written in
 */
@Validated
@ConfigurationProperties("soldout.ticket-email")
public record TicketEmailProperties(
        @NotBlank String from,
        @NotNull URI siteUrl,
        @NotNull ZoneId zone) {}
