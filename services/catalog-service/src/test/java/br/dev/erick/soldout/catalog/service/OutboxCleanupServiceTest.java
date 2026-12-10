package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static java.time.temporal.ChronoUnit.DAYS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.catalog.config.MessagingProperties;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import java.time.Duration;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class OutboxCleanupServiceTest {

    @Mock
    private OutboxMessageRepository repository;

    @Test
    void deletesMessagesPublishedLongerAgoThanTheRetention() {
        MessagingProperties properties = new MessagingProperties(
                3, 1, Duration.ofMillis(200), 100, Duration.ofSeconds(15), Duration.ofDays(7), "0 30 3 * * *");
        when(repository.deletePublishedBefore(NOW.minus(7, DAYS))).thenReturn(42);

        int deleted = new OutboxCleanupService(repository, properties, CLOCK).deleteOldMessages();

        assertThat(deleted).isEqualTo(42);
    }
}
