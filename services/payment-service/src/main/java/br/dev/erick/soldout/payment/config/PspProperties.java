package br.dev.erick.soldout.payment.config;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.net.URI;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * The bank and the guards around it (RNF04).
 *
 * @param url where the bank listens, on the internal network
 * @param apiKey the merchant key sent in X-Api-Key
 * @param webhookSecret the shared secret that signs the bank's webhooks
 * @param connectTimeout how long to wait for a connection
 * @param readTimeout how long to wait for an answer
 * @param retryAttempts attempts of one call, the first included
 * @param retryWait pause before the first retry; it doubles on the next one
 * @param failureRateThreshold failure percentage that opens the circuit
 * @param minimumCalls calls the circuit waits for before judging the rate
 * @param slidingWindow how many of the latest calls the rate looks at
 * @param openDuration how long an open circuit refuses calls before trying again
 */
@Validated
@ConfigurationProperties("soldout.psp")
public record PspProperties(
        @NotNull URI url,
        @NotBlank String apiKey,
        @NotBlank String webhookSecret,
        @NotNull Duration connectTimeout,
        @NotNull Duration readTimeout,
        @Min(1) int retryAttempts,
        @NotNull Duration retryWait,
        @Min(1) @Max(100) int failureRateThreshold,
        @Min(1) int minimumCalls,
        @Min(1) int slidingWindow,
        @NotNull Duration openDuration) {}
