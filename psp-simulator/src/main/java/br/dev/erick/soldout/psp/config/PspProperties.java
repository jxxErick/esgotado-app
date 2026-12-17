package br.dev.erick.soldout.psp.config;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.net.URI;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * The fake bank (docs/02-design.md §8 and §9).
 *
 * @param apiKey what the merchant sends in X-Api-Key to create, cancel and refund charges
 * @param merchantName the name the payer sees in the Pix code
 * @param merchantCity the city in the Pix code
 * @param pixLocation where a dynamic Pix code points; the charge id goes at the end
 * @param pixExpiration how long a Pix charge stays open when the merchant does not say
 * @param cardProcessingDelay how long the bank takes to answer a card charge
 * @param cardDeclineRate share of card charges the bank declines when it starts, from 0 to 1 (RF14); the chaos mode
 *     changes it while the bank runs
 * @param jobInterval pause between two rounds of the bank's jobs (expiring, answering cards, sending webhooks)
 * @param webhookUrl where the merchant receives the webhooks
 * @param webhookSecret the shared secret of the webhook signature
 * @param webhookTimeout how long one webhook delivery waits for the merchant
 * @param webhookMaxAttempts deliveries of one webhook before the bank gives up
 * @param webhookFirstRetry pause before the first retry; it doubles on each failure
 * @param webhookMaxRetry longest pause between two retries
 */
@Validated
@ConfigurationProperties("soldout.psp")
public record PspProperties(
        @NotBlank String apiKey,
        @NotBlank String merchantName,
        @NotBlank String merchantCity,
        @NotBlank String pixLocation,
        @NotNull Duration pixExpiration,
        @NotNull Duration cardProcessingDelay,
        @DecimalMin("0.0") @DecimalMax("1.0") double cardDeclineRate,
        @NotNull Duration jobInterval,
        @NotNull URI webhookUrl,
        @NotBlank String webhookSecret,
        @NotNull Duration webhookTimeout,
        @Min(1) int webhookMaxAttempts,
        @NotNull Duration webhookFirstRetry,
        @NotNull Duration webhookMaxRetry) {}
