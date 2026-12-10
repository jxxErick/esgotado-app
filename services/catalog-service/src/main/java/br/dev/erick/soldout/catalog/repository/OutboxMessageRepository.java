package br.dev.erick.soldout.catalog.repository;

import br.dev.erick.soldout.catalog.model.OutboxMessage;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Limit;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

public interface OutboxMessageRepository extends JpaRepository<OutboxMessage, UUID> {

    /** Held until the transaction ends; only one relay among all instances gets it, which keeps the order. */
    @Query(value = "select pg_try_advisory_xact_lock(:lockKey)", nativeQuery = true)
    boolean tryRelayLock(long lockKey);

    @Query(
            "select message from OutboxMessage message where message.publishedAt is null order by message.sequenceNumber")
    List<OutboxMessage> findPending(Limit limit);

    @Modifying
    @Query("delete from OutboxMessage message where message.publishedAt < :before")
    int deletePublishedBefore(Instant before);
}
