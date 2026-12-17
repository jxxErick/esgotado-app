package br.dev.erick.soldout.psp.dto;

import br.dev.erick.soldout.psp.model.ChaosSettings;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.Duration;

/**
 * The whole chaos mode at once (RF28); all zeros and false turn it off. Shares go from 0 to 1. A webhook delay longer
 * than the order's deadline is how a payment that arrives late turns into a refund.
 */
public record ChaosRequest(
        @NotNull @Min(0) @Max(10_000) Integer latencyMs,
        @NotNull @DecimalMin("0.0") @DecimalMax("1.0") Double errorRate,
        @NotNull Boolean duplicateWebhooks,
        @NotNull @Min(0) @Max(1_800) Integer webhookDelaySeconds,
        @NotNull @DecimalMin("0.0") @DecimalMax("1.0") Double cardDeclineRate) {

    public ChaosSettings toSettings() {
        return new ChaosSettings(
                Duration.ofMillis(latencyMs),
                errorRate,
                duplicateWebhooks,
                Duration.ofSeconds(webhookDelaySeconds),
                cardDeclineRate);
    }
}
