package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.ProcessedMessage;
import java.time.Instant;
import java.util.UUID;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;

public interface ProcessedMessageRepository extends Repository<ProcessedMessage, UUID> {

    /**
     * Records the message as applied and returns 1, or 0 when it already was. A second consumer of the same message
     * waits on the primary key until the first commits, then gets 0.
     */
    @Modifying
    @Query(value = """
            insert into processed_message (message_id, message_type, processed_at)
            values (:messageId, :messageType, :now)
            on conflict (message_id) do nothing
            """, nativeQuery = true)
    int markProcessed(UUID messageId, String messageType, Instant now);
}
