package br.dev.erick.soldout.payment.repository;

import br.dev.erick.soldout.payment.model.Refund;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

public interface RefundRepository extends JpaRepository<Refund, UUID> {

    boolean existsByPaymentId(UUID paymentId);

    /** Locked: the webhook that completes a refund and the call that records it never write it at once. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select refund from Refund refund where refund.id = :refundId")
    Optional<Refund> findLockedById(UUID refundId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select refund from Refund refund where refund.paymentId = :paymentId")
    Optional<Refund> findLockedByPaymentId(UUID paymentId);

    /** Refunds the bank has not taken yet, due for another try, that no other instance has taken. */
    @Query(value = """
            select * from refund
             where status = 'REQUESTED' and psp_refund_id is null and next_attempt_at <= :now
             order by next_attempt_at
             limit :limit
               for update skip locked
            """, nativeQuery = true)
    List<Refund> lockDue(Instant now, int limit);
}
