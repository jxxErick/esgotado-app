package br.dev.erick.soldout.fixture.bad.service;

import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Service;

/** Talks to Kafka directly instead of going through a client, and throws a generic exception. */
@Service
public class KafkaTicketService {

    private final KafkaTemplate<String, String> kafkaTemplate;

    public KafkaTicketService(KafkaTemplate<String, String> kafkaTemplate) {
        this.kafkaTemplate = kafkaTemplate;
    }

    public void publish(String ticketId) {
        if (ticketId.isBlank()) {
            throw new RuntimeException("no ticket");
        }
        kafkaTemplate.send("ticket.events", ticketId);
    }
}
