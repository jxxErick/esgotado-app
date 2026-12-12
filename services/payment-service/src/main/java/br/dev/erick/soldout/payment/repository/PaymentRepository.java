package br.dev.erick.soldout.payment.repository;

import br.dev.erick.soldout.payment.model.Payment;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

public interface PaymentRepository extends JpaRepository<Payment, UUID> {

    Optional<Payment> findByOrderId(UUID orderId);

    boolean existsByOrderId(UUID orderId);

    /** Locked: the webhooks, the order messages and the retry job never change the same payment at once. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select payment from Payment payment where payment.orderId = :orderId")
    Optional<Payment> findLockedByOrderId(UUID orderId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select payment from Payment payment where payment.id = :paymentId")
    Optional<Payment> findLockedById(UUID paymentId);

    /** Charges due for another try that no other instance has taken: SKIP LOCKED splits them between instances. */
    @Query(value = """
            select * from payment
             where status = 'PENDING' and next_attempt_at <= :now
             order by next_attempt_at
             limit :limit
               for update skip locked
            """, nativeQuery = true)
    List<Payment> lockDueCharges(Instant now, int limit);
}
