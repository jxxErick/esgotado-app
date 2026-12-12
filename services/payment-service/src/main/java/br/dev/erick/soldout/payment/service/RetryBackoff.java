package br.dev.erick.soldout.payment.service;

import br.dev.erick.soldout.payment.config.PaymentProperties;
import java.time.Duration;
import java.time.Instant;
import org.springframework.stereotype.Component;

/** The pause after a call the bank did not take: the first one, doubled after each failure, up to the longest (RF20). */
@Component
public class RetryBackoff {

    private final PaymentProperties properties;

    public RetryBackoff(PaymentProperties properties) {
        this.properties = properties;
    }

    /** When to try again after this many failed attempts, the one that just failed included. */
    public Instant nextAttemptAt(int failedAttempts, Instant now) {
        Duration pause = properties.firstRetry();
        for (int failure = 1; failure < failedAttempts && pause.compareTo(properties.maxRetry()) < 0; failure++) {
            pause = pause.multipliedBy(2);
        }
        return now.plus(pause.compareTo(properties.maxRetry()) < 0 ? pause : properties.maxRetry());
    }
}
