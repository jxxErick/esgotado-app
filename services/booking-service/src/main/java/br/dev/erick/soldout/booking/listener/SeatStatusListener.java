package br.dev.erick.soldout.booking.listener;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.service.SeatMapStreamService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/**
 * Feeds the live seat maps open on this instance (T2.7). Each instance reads every change, so it has a group of its
 * own, and it starts from the newest change: the past is already in the map the browser loads.
 */
@Component
public class SeatStatusListener {

    /** Tests wait for this listener to get its partitions before they change seats. */
    public static final String ID = "seat-status";

    private static final Logger log = LoggerFactory.getLogger(SeatStatusListener.class);

    private final SeatMapStreamService seatMapStream;
    private final JsonMapper jsonMapper;

    public SeatStatusListener(SeatMapStreamService seatMapStream, JsonMapper jsonMapper) {
        this.seatMapStream = seatMapStream;
        this.jsonMapper = jsonMapper;
    }

    @KafkaListener(
            id = ID,
            topics = SeatsChangedMessage.TOPIC,
            groupId = "booking-seat-status-${random.uuid}",
            properties = "auto.offset.reset=latest")
    public void onSeatsChanged(String payload) {
        SeatsChangedMessage change;
        try {
            change = jsonMapper.readValue(payload, SeatsChangedMessage.class);
        } catch (JacksonException unreadable) {
            // Only the screen needs it: skipping beats a dead letter for a message nobody will replay
            log.warn("Skipping a seat change that does not match the contract: {}", unreadable.getMessage());
            return;
        }
        seatMapStream.broadcast(change);
    }
}
