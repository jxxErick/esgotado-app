package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.config.WaitingRoomProperties;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.WaitingRoomRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/**
 * Lets the next batch of every open waiting room in (RF25). The job runs every second on each instance, but an
 * event's admission lock lives one interval of that event: the instance that creates it lets the batch in, and no
 * other batch goes until it runs out (docs/02-design.md §7.5).
 */
@Service
public class AdmissionService {

    private static final Logger log = LoggerFactory.getLogger(AdmissionService.class);

    private final EventSaleRepository sales;
    private final WaitingRoomRepository waitingRoom;
    private final BookingMetrics metrics;
    private final WaitingRoomProperties properties;
    private final Clock clock;

    public AdmissionService(
            EventSaleRepository sales,
            WaitingRoomRepository waitingRoom,
            BookingMetrics metrics,
            WaitingRoomProperties properties,
            Clock clock) {
        this.sales = sales;
        this.waitingRoom = waitingRoom;
        this.metrics = metrics;
        this.properties = properties;
        this.clock = clock;
    }

    @Scheduled(fixedDelayString = "${soldout.waiting-room.admission-tick}")
    public void admitDue() {
        Instant now = clock.instant();
        Instant passExpiresAt = now.plus(properties.passDuration());
        long peopleWaiting = 0;
        for (EventSale sale : sales.findByWaitingRoomEnabledTrueAndStartsAtAfter(now)) {
            try {
                List<UUID> admitted = waitingRoom.admitNextBatch(sale, now, passExpiresAt);
                if (!admitted.isEmpty()) {
                    log.info("Admitted {} from the line of event {}", admitted.size(), sale.getId());
                }
                peopleWaiting += waitingRoom.lineLength(sale.getId());
            } catch (DataAccessException exception) {
                // Without Redis the line just waits for the next round; the other events still go
                log.warn("Could not let the next batch into event {}: {}", sale.getId(), exception.getMessage());
            }
        }
        metrics.peopleWaiting(peopleWaiting);
    }
}
