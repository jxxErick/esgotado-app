package br.dev.erick.soldout.psp.model;

import java.time.Duration;

/**
 * How badly the bank behaves (RF28). Everything at zero is a bank that behaves.
 *
 * @param latency pause before the bank answers each merchant call (create, cancel, refund)
 * @param errorRate share of merchant calls that fail with 503, from 0 to 1
 * @param duplicateWebhooks whether every webhook goes out twice, with the same event id
 * @param webhookDelay pause before the first try of each webhook
 * @param cardDeclineRate share of card charges the bank declines, from 0 to 1 (RF14)
 */
public record ChaosSettings(
        Duration latency, double errorRate, boolean duplicateWebhooks, Duration webhookDelay, double cardDeclineRate) {

    public static final ChaosSettings CALM = new ChaosSettings(Duration.ZERO, 0, false, Duration.ZERO, 0);

    public ChaosSettings {
        requireNotNegative(latency, "latency");
        requireNotNegative(webhookDelay, "webhookDelay");
        requireShare(errorRate, "errorRate");
        requireShare(cardDeclineRate, "cardDeclineRate");
    }

    public static ChaosSettings declining(double cardDeclineRate) {
        return new ChaosSettings(Duration.ZERO, 0, false, Duration.ZERO, cardDeclineRate);
    }

    /** Whether the bank misbehaves in any way. */
    public boolean isActive() {
        return !equals(CALM);
    }

    private static void requireNotNegative(Duration duration, String name) {
        if (duration == null || duration.isNegative()) {
            throw new IllegalArgumentException(name + " must be zero or more");
        }
    }

    private static void requireShare(double share, String name) {
        if (!(share >= 0 && share <= 1)) {
            throw new IllegalArgumentException(name + " must be between 0 and 1");
        }
    }
}
