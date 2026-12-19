package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.Coupon;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CouponRepository extends JpaRepository<Coupon, UUID> {

    /** The organizer's list, oldest first. */
    List<Coupon> findByEventIdOrderByCreatedAtAsc(UUID eventId);

    boolean existsByEventIdAndCode(UUID eventId, String code);

    Optional<Coupon> findByEventIdAndCode(UUID eventId, String code);
}
