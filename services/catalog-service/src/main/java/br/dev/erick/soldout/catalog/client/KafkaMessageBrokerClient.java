package br.dev.erick.soldout.catalog.client;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.catalog.config.MessagingProperties;
import br.dev.erick.soldout.catalog.exception.MessageDeliveryException;
import br.dev.erick.soldout.catalog.model.OutboxMessage;
import java.util.List;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.support.SendResult;
import org.springframework.stereotype.Component;

/** Kafka with acks=all and an idempotent producer: the order of each key survives retries (docs/02-design.md §4). */
@Component
public class KafkaMessageBrokerClient implements MessageBrokerClient {

    private final KafkaTemplate<String, String> kafkaTemplate;
    private final MessagingProperties properties;

    public KafkaMessageBrokerClient(KafkaTemplate<String, String> kafkaTemplate, MessagingProperties properties) {
        this.kafkaTemplate = kafkaTemplate;
        this.properties = properties;
    }

    @Override
    public void deliver(List<OutboxMessage> messages) {
        CompletableFuture<?>[] sends = messages.stream().map(this::send).toArray(CompletableFuture[]::new);
        try {
            CompletableFuture.allOf(sends).get(properties.sendTimeout().toMillis(), TimeUnit.MILLISECONDS);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new MessageDeliveryException("Interrupted while waiting for Kafka", exception);
        } catch (ExecutionException | TimeoutException exception) {
            throw new MessageDeliveryException("Kafka did not confirm " + messages.size() + " messages", exception);
        }
    }

    private CompletableFuture<SendResult<String, String>> send(OutboxMessage message) {
        ProducerRecord<String, String> record =
                new ProducerRecord<>(message.getTopic(), message.getMessageKey(), message.getPayload());
        record.headers()
                .add("message-id", message.getId().toString().getBytes(UTF_8))
                .add("message-type", message.getMessageType().getBytes(UTF_8))
                .add("occurred-at", message.getCreatedAt().toString().getBytes(UTF_8));
        return kafkaTemplate.send(record);
    }
}
