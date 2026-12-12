package br.dev.erick.soldout.payment.config;

import br.dev.erick.soldout.payment.dto.OrderPlacedMessage;
import br.dev.erick.soldout.payment.dto.PaymentApprovedMessage;
import org.apache.kafka.clients.admin.NewTopic;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.TopicBuilder;
import org.springframework.kafka.core.KafkaAdmin;

/**
 * The broker does not create topics on its own. Payment creates the one it publishes to, the one it reads and its
 * dead letters, so it does not depend on starting after booking.
 */
@Configuration
public class KafkaTopicsConfig {

    /** Where a message goes after its last failed try: {@code <topic>.DLT} (docs/02-design.md §6). */
    public static final String DEAD_LETTER_SUFFIX = ".DLT";

    @Bean
    KafkaAdmin.NewTopics paymentTopics(MessagingProperties properties) {
        return new KafkaAdmin.NewTopics(
                topic(OrderPlacedMessage.TOPIC, properties),
                topic(OrderPlacedMessage.TOPIC + DEAD_LETTER_SUFFIX, properties),
                topic(PaymentApprovedMessage.TOPIC, properties));
    }

    private static NewTopic topic(String name, MessagingProperties properties) {
        return TopicBuilder.name(name)
                .partitions(properties.partitions())
                .replicas(properties.replicas())
                .build();
    }
}
