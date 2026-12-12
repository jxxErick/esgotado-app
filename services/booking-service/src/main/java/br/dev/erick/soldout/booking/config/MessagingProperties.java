package br.dev.erick.soldout.booking.config;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * Topics, consumers and the outbox relay (docs/02-design.md §4 and §6).
 *
 * @param partitions partitions of each topic this service creates
 * @param replicas replicas of each topic (1 with a single broker)
 * @param retries how many times a failed message is tried again before it goes to the dead letter topic
 * @param relayInterval pause between two relay rounds
 * @param relayBatchSize most messages sent in one round
 * @param sendTimeout how long the relay waits for Kafka to confirm a batch
 * @param retention how long published messages stay in the table
 * @param cleanupCron when the old published messages are deleted
 */
@Validated
@ConfigurationProperties("soldout.messaging")
public record MessagingProperties(
        @Min(1) int partitions,
        @Min(1) int replicas,
        @Min(0) int retries,
        @NotNull Duration relayInterval,
        @Min(1) int relayBatchSize,
        @NotNull Duration sendTimeout,
        @NotNull Duration retention,
        @NotBlank String cleanupCron) {}
