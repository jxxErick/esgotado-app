package br.dev.erick.soldout.catalog.config;

import jakarta.validation.constraints.Min;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** @param maxSeatsPerVenue the biggest venue the organizer can register (RF01) */
@Validated
@ConfigurationProperties("soldout.catalog")
public record CatalogProperties(@Min(1) int maxSeatsPerVenue) {}
