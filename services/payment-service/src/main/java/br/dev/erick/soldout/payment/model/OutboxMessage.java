package br.dev.erick.soldout.payment.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import java.time.Instant;
import java.util.UUID;

/** A business message saved with the change that caused it; the relay sends it to Kafka (docs/02-design.md §6). */
@Entity
public class OutboxMessage {

    /** Also the message-id header: consumers use it to ignore repeats. */
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(insertable = false, updatable = false)
    private Long sequenceNumber;

    private String topic;
    private String messageKey;
    private String messageType;
    private String payload;

    /** The W3C traceparent of the work that wrote the message: its delivery joins that trace (docs/02-design.md §12). */
    private String traceparent;

    private Instant createdAt;
    private Instant publishedAt;

    protected OutboxMessage() {}

    public OutboxMessage(
            String topic,
            String messageKey,
            String messageType,
            String payload,
            String traceparent,
            Instant createdAt) {
        this.topic = topic;
        this.messageKey = messageKey;
        this.messageType = messageType;
        this.payload = payload;
        this.traceparent = traceparent;
        this.createdAt = createdAt;
    }

    public void markPublished(Instant now) {
        publishedAt = now;
    }

    public boolean isPublished() {
        return publishedAt != null;
    }

    public UUID getId() {
        return id;
    }

    public String getTopic() {
        return topic;
    }

    public String getMessageKey() {
        return messageKey;
    }

    public String getMessageType() {
        return messageType;
    }

    public String getPayload() {
        return payload;
    }

    public String getTraceparent() {
        return traceparent;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getPublishedAt() {
        return publishedAt;
    }
}
