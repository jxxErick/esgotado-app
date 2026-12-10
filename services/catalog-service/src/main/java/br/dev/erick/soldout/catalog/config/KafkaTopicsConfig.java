package br.dev.erick.soldout.catalog.config;

import br.dev.erick.soldout.catalog.dto.EventPublishedMessage;
import org.apache.kafka.clients.admin.NewTopic;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.TopicBuilder;

/** The broker does not create topics on its own: each service creates the ones it publishes to. */
@Configuration
public class KafkaTopicsConfig {

    @Bean
    NewTopic catalogEventsTopic(MessagingProperties properties) {
        return TopicBuilder.name(EventPublishedMessage.TOPIC)
                .partitions(properties.partitions())
                .replicas(properties.replicas())
                .build();
    }
}
