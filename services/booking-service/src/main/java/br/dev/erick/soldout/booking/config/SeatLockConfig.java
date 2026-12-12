package br.dev.erick.soldout.booking.config;

import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.SeatLockRepository;
import br.dev.erick.soldout.booking.service.lock.PostgresSeatLockStrategy;
import br.dev.erick.soldout.booking.service.lock.RedisSeatLockStrategy;
import br.dev.erick.soldout.booking.service.lock.SeatLockStrategy;
import java.time.Clock;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** soldout.booking.seat-lock picks the lock; both pass the same contract test (docs/02-design.md §5). */
@Configuration
public class SeatLockConfig {

    private static final Logger log = LoggerFactory.getLogger(SeatLockConfig.class);

    @Bean
    SeatLockStrategy seatLockStrategy(
            BookingProperties properties, EventSeatRepository seats, SeatLockRepository seatLocks, Clock clock) {
        SeatLockStrategy database = new PostgresSeatLockStrategy(seats, clock);
        SeatLockStrategy chosen = switch (properties.seatLock()) {
            case POSTGRES -> database;
            case REDIS -> new RedisSeatLockStrategy(database, seatLocks, clock);
        };
        log.info("Seat lock: {}", chosen.getClass().getSimpleName());
        return chosen;
    }
}
