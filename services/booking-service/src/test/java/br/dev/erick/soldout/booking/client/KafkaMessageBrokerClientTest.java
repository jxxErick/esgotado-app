package br.dev.erick.soldout.booking.client;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.config.MessagingProperties;
import br.dev.erick.soldout.booking.model.OutboxMessage;
import br.dev.erick.soldout.booking.service.TestTracing;
import io.micrometer.tracing.TraceContext;
import io.micrometer.tracing.Tracer;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.junit.jupiter.api.Test;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.test.util.ReflectionTestUtils;

class KafkaMessageBrokerClientTest {

    private static final String TRACE_ID = "0af7651916cd43dd8448eb211c80319c";
    private static final String SPAN_ID = "b7ad6b7169203331";

    @SuppressWarnings("unchecked")
    private final KafkaTemplate<String, String> kafkaTemplate = mock(KafkaTemplate.class);

    private final Tracer tracer = TestTracing.tracer();
    private final KafkaMessageBrokerClient client = new KafkaMessageBrokerClient(
            kafkaTemplate,
            tracer,
            new MessagingProperties(
                    3, 1, 3, Duration.ofMillis(200), 100, Duration.ofSeconds(15), Duration.ofDays(7), "0 30 3 * * *"));

    @Test
    @SuppressWarnings("unchecked")
    void sendsEachMessageInTheTraceThatWroteIt() {
        List<Optional<TraceContext>> sentIn = new ArrayList<>();
        when(kafkaTemplate.send(any(ProducerRecord.class))).thenAnswer(call -> {
            sentIn.add(Optional.ofNullable(tracer.currentTraceContext().context()));
            return CompletableFuture.completedFuture(null);
        });

        client.deliver(List.of(message("00-" + TRACE_ID + "-" + SPAN_ID + "-01"), message(null)));

        assertThat(sentIn).hasSize(2);
        assertThat(sentIn.get(0)).hasValueSatisfying(context -> {
            assertThat(context.traceId()).isEqualTo(TRACE_ID);
            assertThat(context.spanId()).isEqualTo(SPAN_ID);
            assertThat(context.sampled()).isTrue();
        });
        // Without a traceparent the send starts a trace of its own; afterwards the scope is as it was
        assertThat(sentIn.get(1)).isEmpty();
        assertThat(tracer.currentTraceContext().context()).isNull();
    }

    private static OutboxMessage message(String traceparent) {
        OutboxMessage message = new OutboxMessage(
                "topic", "key", "Something", "{}", traceparent, Instant.parse("2027-03-01T12:00:00Z"));
        ReflectionTestUtils.setField(message, "id", UUID.randomUUID());
        return message;
    }
}
