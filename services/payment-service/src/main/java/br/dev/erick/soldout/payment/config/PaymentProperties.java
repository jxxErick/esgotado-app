package br.dev.erick.soldout.payment.config;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * Charges and refunds the bank did not take at first (RF20), and the webhooks (RF19).
 *
 * @param retryInterval pause between two rounds of the retry jobs
 * @param retryBatchSize most charges or refunds one round tries
 * @param claimDuration how long one attempt keeps the other instances away from the same charge
 * @param firstRetry pause after the first failure; it doubles after each one
 * @param maxRetry longest pause between two attempts
 * @param webhookTolerance how far a webhook's timestamp may be from now
 */
@Validated
@ConfigurationProperties("soldout.payment")
public record PaymentProperties(
        @NotNull Duration retryInterval,
        @Min(1) int retryBatchSize,
        @NotNull Duration claimDuration,
        @NotNull Duration firstRetry,
        @NotNull Duration maxRetry,
        @NotNull Duration webhookTolerance) {}
