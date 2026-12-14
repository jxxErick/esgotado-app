package br.dev.erick.soldout.booking.model;

import java.time.Duration;
import java.time.Instant;

/**
 * Where a customer stands in an event's waiting room, read in one atomic step: in line, let in with a pass, or
 * neither.
 *
 * @param position place in line, from 1; 0 when not in line
 * @param passExpiresAt when the pass runs out; null unless let in
 * @param untilNextBatch how long until the event may let its next batch in; zero when it may now
 */
public record QueueSpot(long position, Instant passExpiresAt, Duration untilNextBatch) {

    public static QueueSpot inLine(long position, Duration untilNextBatch) {
        return new QueueSpot(position, null, untilNextBatch);
    }

    public static QueueSpot admitted(Instant passExpiresAt) {
        return new QueueSpot(0, passExpiresAt, Duration.ZERO);
    }

    public static QueueSpot outside(Duration untilNextBatch) {
        return new QueueSpot(0, null, untilNextBatch);
    }

    public boolean isAdmitted() {
        return passExpiresAt != null;
    }

    public boolean isInLine() {
        return position > 0;
    }
}
