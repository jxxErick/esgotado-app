package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.Coupon;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

public interface CouponRepository extends JpaRepository<Coupon, UUID> {

    /** The organizer's list, oldest first. */
    List<Coupon> findByEventIdOrderByCreatedAtAsc(UUID eventId);

    boolean existsByEventIdAndCode(UUID eventId, String code);

    Optional<Coupon> findByEventIdAndCode(UUID eventId, String code);

    /** One use more, only while one is left; 0 rows means the last one went to another order. */
    @Modifying(flushAutomatically = true)
    @Query(value = """
            update coupon set used = used + 1
             where id = :couponId and used < max_uses
            """, nativeQuery = true)
    int takeUse(UUID couponId);

    /** One use back, never below none. */
    @Modifying(flushAutomatically = true)
    @Query(value = """
            update coupon set used = used - 1
             where event_id = :eventId and code = :code and used > 0
            """, nativeQuery = true)
    int giveBackUse(UUID eventId, String code);
}
