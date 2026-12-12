package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.HoldStatus;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

public interface HoldRepository extends JpaRepository<Hold, UUID> {

    /**
     * Makes one customer's hold requests wait for each other until the transaction ends, so the idempotency check
     * and the one-active-hold rule cannot race between two instances (RF09). The two-key form keeps these locks apart
     * from the single-key ones, such as the outbox relay's.
     */
    @Query(value = """
            select 1 from (select pg_advisory_xact_lock(1, hashtext(cast(:customerId as text)))) as locked
            """, nativeQuery = true)
    int lockCustomer(UUID customerId);

    Optional<Hold> findByCustomerIdAndIdempotencyKey(UUID customerId, String idempotencyKey);

    /** Locked, so the customer and the expiration job never both end the same hold. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select hold from Hold hold where hold.id = :holdId")
    Optional<Hold> findLockedById(UUID holdId);

    /**
     * The hold behind an order, locked. Whatever decides an order (payment result, expiration) locks its hold first,
     * so two of them never decide the same order at once and never deadlock.
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
            select hold from Hold hold
             where hold.id = (select o.holdId from CustomerOrder o where o.id = :orderId)
            """)
    Optional<Hold> findLockedByOrderId(UUID orderId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<Hold> findByEventIdAndCustomerIdAndStatus(UUID eventId, UUID customerId, HoldStatus status);

    /**
     * Due holds that no other instance is expiring right now: SKIP LOCKED makes each instance take a different batch
     * instead of waiting for the same rows (docs/02-design.md §5).
     */
    @Query(value = """
            select * from hold
             where status = 'ACTIVE' and expires_at <= :now
             order by expires_at
             limit :limit
               for update skip locked
            """, nativeQuery = true)
    List<Hold> lockDue(Instant now, int limit);
}
