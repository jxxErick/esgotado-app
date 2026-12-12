package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Frees the seats of holds whose time ran out (RF10). It runs on every instance; SKIP LOCKED gives each one a
 * different batch, so they share the work instead of waiting for each other (docs/02-design.md §5).
 */
@Service
public class HoldExpirationService {

    private static final Logger log = LoggerFactory.getLogger(HoldExpirationService.class);

    private final HoldRepository holds;
    private final HoldService holdService;
    private final BookingProperties properties;
    private final Clock clock;

    public HoldExpirationService(
            HoldRepository holds, HoldService holdService, BookingProperties properties, Clock clock) {
        this.holds = holds;
        this.holdService = holdService;
        this.properties = properties;
        this.clock = clock;
    }

    @Scheduled(fixedDelayString = "${soldout.booking.expiration-interval}")
    @Transactional
    public void expireDue() {
        Instant now = clock.instant();
        List<Hold> due = holds.lockDue(now, properties.expirationBatchSize());
        due.forEach(hold -> holdService.expire(hold, now));
        if (!due.isEmpty()) {
            log.info("Expired {} holds", due.size());
        }
    }
}
