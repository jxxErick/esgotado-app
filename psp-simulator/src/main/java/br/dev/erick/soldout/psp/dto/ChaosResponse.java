package br.dev.erick.soldout.psp.dto;

import br.dev.erick.soldout.psp.model.ChaosSettings;

/** The chaos mode in use; active is false only when everything is at zero. */
public record ChaosResponse(
        long latencyMs,
        double errorRate,
        boolean duplicateWebhooks,
        long webhookDelaySeconds,
        double cardDeclineRate,
        boolean active) {

    public static ChaosResponse of(ChaosSettings settings) {
        return new ChaosResponse(
                settings.latency().toMillis(),
                settings.errorRate(),
                settings.duplicateWebhooks(),
                settings.webhookDelay().toSeconds(),
                settings.cardDeclineRate(),
                settings.isActive());
    }
}
