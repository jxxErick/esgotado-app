package br.dev.erick.soldout.catalog.model;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;

/** Whether buyers queue before choosing seats, and how many get in at a time (RF02, RF24). */
@Embeddable
public record WaitingRoom(
        @Column(name = "waiting_room_enabled") boolean enabled,
        @Column(name = "admission_batch_size") int batchSize,
        @Column(name = "admission_interval_seconds") int intervalSeconds) {

    public static WaitingRoom off() {
        return new WaitingRoom(false, 50, 10);
    }
}
