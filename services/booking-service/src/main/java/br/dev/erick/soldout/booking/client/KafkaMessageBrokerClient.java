package br.dev.erick.soldout.booking.client;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.booking.config.MessagingProperties;
import br.dev.erick.soldout.booking.exception.MessageDeliveryException;
import br.dev.erick.soldout.booking.model.OutboxMessage;
import io.micrometer.tracing.CurrentTraceContext;
import io.micrometer.tracing.TraceContext;
import io.micrometer.tracing.Tracer;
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
    private final Tracer tracer;
    private final MessagingProperties properties;

    public KafkaMessageBrokerClient(
            KafkaTemplate<String, String> kafkaTemplate, Tracer tracer, MessagingProperties properties) {
        this.kafkaTemplate = kafkaTemplate;
        this.tracer = tracer;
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
        // The send span joins the trace that wrote the message, and its traceparent goes in the headers
        try (CurrentTraceContext.Scope scope = traceOf(message)) {
            return kafkaTemplate.send(record);
        }
    }

    /** Puts the span that wrote the message back in scope; a message without one starts a trace of its own. */
    private CurrentTraceContext.Scope traceOf(OutboxMessage message) {
        String traceparent = message.getTraceparent();
        String[] fields = traceparent == null ? new String[0] : traceparent.split("-");
        if (fields.length != 4) {
            return CurrentTraceContext.Scope.NOOP;
        }
        TraceContext context = tracer.traceContextBuilder()
                .traceId(fields[1])
                .spanId(fields[2])
                .sampled("01".equals(fields[3]))
                .build();
        return tracer.currentTraceContext().newScope(context);
    }
}
