package br.dev.erick.soldout.booking.config;

import jakarta.validation.constraints.Min;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * Topics and consumers (docs/02-design.md §4 and §6).
 *
 * @param partitions partitions of each topic this service creates
 * @param replicas replicas of each topic (1 with a single broker)
 * @param retries how many times a failed message is tried again before it goes to the dead letter topic
 */
@Validated
@ConfigurationProperties("soldout.messaging")
public record MessagingProperties(
        @Min(1) int partitions,
        @Min(1) int replicas,
        @Min(0) int retries) {}
