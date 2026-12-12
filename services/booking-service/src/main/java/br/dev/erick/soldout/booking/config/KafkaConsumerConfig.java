package br.dev.erick.soldout.booking.config;

import br.dev.erick.soldout.booking.exception.InvalidMessageException;
import org.apache.kafka.common.TopicPartition;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.listener.DeadLetterPublishingRecoverer;
import org.springframework.kafka.listener.DefaultErrorHandler;
import org.springframework.kafka.support.ExponentialBackOffWithMaxRetries;

/** A message that keeps failing does not block its partition: after the last try it goes to {@code <topic>.DLT}. */
@Configuration
public class KafkaConsumerConfig {

    @Bean
    DefaultErrorHandler kafkaErrorHandler(KafkaTemplate<String, String> kafkaTemplate, MessagingProperties properties) {
        DeadLetterPublishingRecoverer deadLetters = new DeadLetterPublishingRecoverer(
                kafkaTemplate,
                (record, error) ->
                        new TopicPartition(record.topic() + KafkaTopicsConfig.DEAD_LETTER_SUFFIX, record.partition()));
        ExponentialBackOffWithMaxRetries backOff = new ExponentialBackOffWithMaxRetries(properties.retries());
        backOff.setInitialInterval(500);
        backOff.setMultiplier(2);
        DefaultErrorHandler errorHandler = new DefaultErrorHandler(deadLetters, backOff);
        // Trying a message we cannot read again will not make it readable
        errorHandler.addNotRetryableExceptions(InvalidMessageException.class);
        return errorHandler;
    }
}
