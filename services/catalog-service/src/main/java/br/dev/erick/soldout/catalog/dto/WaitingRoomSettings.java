package br.dev.erick.soldout.catalog.dto;

import br.dev.erick.soldout.catalog.model.WaitingRoom;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

/**
 * The waiting room as the organizer sets it: on or off, how many buyers get in per batch and how often. Request numbers
 * are boxed, so a missing one comes back as a field error instead of an unreadable body.
 */
public record WaitingRoomSettings(
        @NotNull Boolean enabled,
        @NotNull @Min(1) @Max(1000) Integer batchSize,
        @NotNull @Min(1) @Max(300) Integer intervalSeconds) {

    public static WaitingRoomSettings from(WaitingRoom waitingRoom) {
        return new WaitingRoomSettings(waitingRoom.enabled(), waitingRoom.batchSize(), waitingRoom.intervalSeconds());
    }

    public WaitingRoom toWaitingRoom() {
        return new WaitingRoom(enabled, batchSize, intervalSeconds);
    }
}
