package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.TICKET_EMAIL;
import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class RetryBackoffTest {

    private final RetryBackoff backoff = new RetryBackoff(TICKET_EMAIL);

    @ParameterizedTest(name = "after {0} failure(s), waits {1}s")
    @CsvSource({"1, 30", "2, 60", "3, 120", "7, 1920", "8, 3600", "9, 3600", "1000, 3600"})
    void doublesThePauseUpToTheLongest(int failedAttempts, long seconds) {
        assertThat(backoff.nextAttemptAt(failedAttempts, NOW)).isEqualTo(NOW.plusSeconds(seconds));
    }
}
