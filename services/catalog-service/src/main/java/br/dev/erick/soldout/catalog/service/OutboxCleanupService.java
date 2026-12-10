package br.dev.erick.soldout.catalog.service;

import br.dev.erick.soldout.catalog.config.MessagingProperties;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import java.time.Clock;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Deletes messages published longer ago than the retention (7 days by default). */
@Service
public class OutboxCleanupService {

    private static final Logger log = LoggerFactory.getLogger(OutboxCleanupService.class);

    private final OutboxMessageRepository repository;
    private final MessagingProperties properties;
    private final Clock clock;

    public OutboxCleanupService(OutboxMessageRepository repository, MessagingProperties properties, Clock clock) {
        this.repository = repository;
        this.properties = properties;
        this.clock = clock;
    }

    @Scheduled(cron = "${soldout.messaging.cleanup-cron}")
    @Transactional
    public int deleteOldMessages() {
        int deleted = repository.deletePublishedBefore(clock.instant().minus(properties.retention()));
        if (deleted > 0) {
            log.info("Deleted {} published outbox messages", deleted);
        }
        return deleted;
    }
}
