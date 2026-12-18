package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.QueueState;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;

/**
 * A customer's turn in the waiting room: the place in line with the expected wait, or the pass (RF24, RF25).
 *
 * @param position place in line, from 1 (only while waiting)
 * @param estimatedWaitSeconds rough wait until this customer's batch goes in (only while waiting)
 * @param retryAfterSeconds when to ask again: after about half the wait, in whole batches, and never later than this
 *     customer's own batch (only while waiting)
 * @param pass what POST /holds expects in X-Queue-Pass (only once let in)
 * @param passExpiresAt when the pass stops working (only once let in)
 */
public record WaitingRoomResponse(
        UUID eventId,
        QueueState state,
        Long position,
        Long estimatedWaitSeconds,
        Long retryAfterSeconds,
        String pass,
        Instant passExpiresAt) {

    public static WaitingRoomResponse waiting(
            UUID eventId, long position, Duration estimatedWait, Duration retryAfter) {
        return new WaitingRoomResponse(
                eventId, QueueState.WAITING, position, estimatedWait.toSeconds(), retryAfter.toSeconds(), null, null);
    }

    public static WaitingRoomResponse admitted(UUID eventId, String pass, Instant passExpiresAt) {
        return new WaitingRoomResponse(eventId, QueueState.ADMITTED, null, null, null, pass, passExpiresAt);
    }
}
