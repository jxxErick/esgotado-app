package br.dev.erick.soldout.booking.client;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import java.time.Clock;
import java.util.UUID;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

/** seat.status, keyed by event, so the changes of one event arrive in order (docs/02-design.md §4). */
@Component
public class KafkaSeatStatusClient implements SeatStatusClient {

    private static final Logger log = LoggerFactory.getLogger(KafkaSeatStatusClient.class);

    private final KafkaTemplate<String, String> kafkaTemplate;
    private final JsonMapper jsonMapper;
    private final Clock clock;

    public KafkaSeatStatusClient(KafkaTemplate<String, String> kafkaTemplate, JsonMapper jsonMapper, Clock clock) {
        this.kafkaTemplate = kafkaTemplate;
        this.jsonMapper = jsonMapper;
        this.clock = clock;
    }

    @Override
    public void broadcast(SeatsChangedMessage change) {
        try {
            ProducerRecord<String, String> record = new ProducerRecord<>(
                    SeatsChangedMessage.TOPIC, change.eventId().toString(), jsonMapper.writeValueAsString(change));
            record.headers()
                    .add("message-id", UUID.randomUUID().toString().getBytes(UTF_8))
                    .add("message-type", SeatsChangedMessage.TYPE.getBytes(UTF_8))
                    .add("occurred-at", clock.instant().toString().getBytes(UTF_8));
            kafkaTemplate.send(record).whenComplete((result, error) -> {
                if (error != null) {
                    lost(change, error);
                }
            });
        } catch (RuntimeException error) {
            lost(change, error);
        }
    }

    private static void lost(SeatsChangedMessage change, Throwable error) {
        log.warn(
                "A change of {} seats of event {} did not reach the live maps: {}",
                change.seats().size(),
                change.eventId(),
                error.getMessage());
    }
}
