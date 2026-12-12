package br.dev.erick.soldout.booking.config;

import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.dto.OrderPlacedMessage;
import br.dev.erick.soldout.booking.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import org.apache.kafka.clients.admin.NewTopic;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.TopicBuilder;
import org.springframework.kafka.core.KafkaAdmin;

/**
 * The broker does not create topics on its own. Booking creates the ones it publishes to (seat status, orders and the
 * dead letters) and the ones it reads, so it does not depend on starting after the catalog or the payment service.
 */
@Configuration
public class KafkaTopicsConfig {

    /** Where a message goes after its last failed try: {@code <topic>.DLT} (docs/02-design.md §6). */
    public static final String DEAD_LETTER_SUFFIX = ".DLT";

    @Bean
    KafkaAdmin.NewTopics bookingTopics(MessagingProperties properties) {
        return new KafkaAdmin.NewTopics(
                topic(EventPublishedMessage.TOPIC, properties),
                topic(EventPublishedMessage.TOPIC + DEAD_LETTER_SUFFIX, properties),
                topic(SeatsChangedMessage.TOPIC, properties),
                topic(OrderPlacedMessage.TOPIC, properties),
                topic(PaymentApprovedMessage.TOPIC, properties),
                topic(PaymentApprovedMessage.TOPIC + DEAD_LETTER_SUFFIX, properties));
    }

    private static NewTopic topic(String name, MessagingProperties properties) {
        return TopicBuilder.name(name)
                .partitions(properties.partitions())
                .replicas(properties.replicas())
                .build();
    }
}
