package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import java.time.Instant;
import java.util.UUID;

/** Inbox entry: a message whose effect is already in the database (docs/02-design.md §6). */
@Entity
public class ProcessedMessage {

    @Id
    private UUID messageId;

    private String messageType;
    private Instant processedAt;

    protected ProcessedMessage() {}

    public UUID getMessageId() {
        return messageId;
    }

    public String getMessageType() {
        return messageType;
    }

    public Instant getProcessedAt() {
        return processedAt;
    }
}
