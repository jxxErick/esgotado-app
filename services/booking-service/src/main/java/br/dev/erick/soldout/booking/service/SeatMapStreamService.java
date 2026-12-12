package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.context.event.ContextClosedEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/**
 * The live seat map (RF08). Every instance hears every SeatsChanged through Kafka and tells the watchers connected to
 * it, so a hold made on one instance shows up on the maps open on the other.
 */
@Service
public class SeatMapStreamService {

    private final EventSaleRepository sales;
    private final Map<UUID, Set<SeatMapWatcher>> watchersByEvent = new ConcurrentHashMap<>();

    public SeatMapStreamService(EventSaleRepository sales) {
        this.sales = sales;
    }

    public void watch(UUID eventId, SeatMapWatcher watcher) {
        if (!sales.existsById(eventId)) {
            throw new NotFoundException(EventSaleService.SALE_NOT_FOUND);
        }
        watchersByEvent
                .computeIfAbsent(eventId, id -> ConcurrentHashMap.newKeySet())
                .add(watcher);
    }

    public void unwatch(UUID eventId, SeatMapWatcher watcher) {
        Set<SeatMapWatcher> watchers = watchersByEvent.get(eventId);
        if (watchers != null) {
            watchers.remove(watcher);
        }
    }

    public void broadcast(SeatsChangedMessage change) {
        Set<SeatMapWatcher> watchers = watchersByEvent.get(change.eventId());
        if (watchers != null) {
            watchers.removeIf(watcher -> !watcher.send(change));
        }
    }

    @Scheduled(fixedRateString = "${soldout.booking.stream-heartbeat}")
    public void keepAlive() {
        watchersByEvent.values().forEach(watchers -> watchers.removeIf(watcher -> !watcher.keepAlive()));
    }

    /**
     * Closes every stream as soon as shutdown starts, before the server waits for open requests: the browsers
     * reconnect to the other instance instead of holding this one up.
     */
    @EventListener(ContextClosedEvent.class)
    public void disconnectAll() {
        watchersByEvent.values().forEach(watchers -> watchers.forEach(SeatMapWatcher::close));
        watchersByEvent.clear();
    }
}
