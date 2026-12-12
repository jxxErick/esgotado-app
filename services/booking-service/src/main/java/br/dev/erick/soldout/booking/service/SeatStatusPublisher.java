package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.client.SeatStatusClient;
import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.model.SeatStatus;
import java.util.Collection;
import java.util.UUID;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Announces seat changes once they are committed, so no map ever shows a hold that rolled back. No outbox on purpose:
 * the message only serves the screen, and a browser that misses one reloads the map (docs/02-design.md §6).
 */
@Component
public class SeatStatusPublisher {

    private final SeatStatusClient client;

    public SeatStatusPublisher(SeatStatusClient client) {
        this.client = client;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void publishAfterCommit(UUID eventId, Collection<UUID> seatIds, SeatStatus status) {
        if (seatIds.isEmpty()) {
            return;
        }
        SeatsChangedMessage change = SeatsChangedMessage.of(eventId, seatIds, status);
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                client.broadcast(change);
            }
        });
    }
}
