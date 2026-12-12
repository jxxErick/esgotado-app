package br.dev.erick.soldout.payment.service;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.paymentProperties;
import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class RetryBackoffTest {

    private final RetryBackoff backoff = new RetryBackoff(paymentProperties());

    @ParameterizedTest(name = "after {0} failure(s), waits {1}s")
    @CsvSource({"1, 2", "2, 4", "3, 8", "4, 16", "5, 32", "6, 60", "7, 60", "1000, 60"})
    void doublesThePauseUpToTheLongest(int failedAttempts, long seconds) {
        assertThat(backoff.nextAttemptAt(failedAttempts, NOW)).isEqualTo(NOW.plusSeconds(seconds));
    }
}
