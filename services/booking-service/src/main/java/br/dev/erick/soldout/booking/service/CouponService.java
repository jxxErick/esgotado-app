package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.CouponResponse;
import br.dev.erick.soldout.booking.dto.CreateCouponRequest;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.exception.ConflictException;
import br.dev.erick.soldout.booking.exception.ForbiddenException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.Coupon;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.repository.CouponRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** The discount coupons of an event. Only its own organizer creates and sees them (RF06). */
@Service
public class CouponService {

    private static final Logger log = LoggerFactory.getLogger(CouponService.class);

    private final CouponRepository coupons;
    private final EventSaleRepository sales;
    private final Clock clock;

    public CouponService(CouponRepository coupons, EventSaleRepository sales, Clock clock) {
        this.coupons = coupons;
        this.sales = sales;
        this.clock = clock;
    }

    /** One code per event; the unique key on (event, code) still stops two requests racing for the same code. */
    @Transactional
    public CouponResponse create(UUID eventId, UUID organizerId, CreateCouponRequest request) {
        EventSale sale = ownSale(eventId, organizerId);
        Instant now = clock.instant();
        if (sale.isOverAt(now)) {
            throw new BusinessRuleException("As vendas deste evento já terminaram.");
        }
        String code = Coupon.normalize(request.code());
        if (coupons.existsByEventIdAndCode(eventId, code)) {
            throw new ConflictException("Este evento já tem o cupom " + code + ".");
        }
        Coupon coupon = coupons.save(new Coupon(eventId, code, request.percentOff(), request.maxUses(), now));
        log.info(
                "Coupon {} created for event {}: {}% off, {} uses",
                code, eventId, coupon.getPercentOff(), coupon.getMaxUses());
        return CouponResponse.of(coupon);
    }

    @Transactional(readOnly = true)
    public List<CouponResponse> list(UUID eventId, UUID organizerId) {
        ownSale(eventId, organizerId);
        return coupons.findByEventIdOrderByCreatedAtAsc(eventId).stream()
                .map(CouponResponse::of)
                .toList();
    }

    /**
     * The coupon a buyer typed, while it still has uses; a blank code means no coupon. Reading it takes no use: only
     * placing the order does.
     */
    public Optional<Coupon> usable(UUID eventId, String code) {
        if (code == null || code.isBlank()) {
            return Optional.empty();
        }
        String typed = Coupon.normalize(code);
        Coupon coupon = coupons.findByEventIdAndCode(eventId, typed)
                .orElseThrow(() -> new BusinessRuleException("O cupom " + typed + " não vale para este evento."));
        if (coupon.isUsedUp()) {
            throw usedUp(coupon);
        }
        return Optional.of(coupon);
    }

    /**
     * Takes one use for the order being placed. The coupon's row stays locked until that order commits, so two orders
     * racing for the last use never both get it.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void take(Coupon coupon) {
        if (coupons.takeUse(coupon.getId()) == 0) {
            throw usedUp(coupon);
        }
    }

    /** An order that ended without the money gives its use back; one without a coupon has nothing to give. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void giveBack(UUID eventId, String couponCode) {
        if (couponCode != null) {
            coupons.giveBackUse(eventId, couponCode);
        }
    }

    private static ConflictException usedUp(Coupon coupon) {
        return new ConflictException("O cupom " + coupon.getCode() + " já foi usado todas as vezes.");
    }

    private EventSale ownSale(UUID eventId, UUID organizerId) {
        EventSale sale =
                sales.findById(eventId).orElseThrow(() -> new NotFoundException(EventSaleService.SALE_NOT_FOUND));
        if (!sale.isOrganizedBy(organizerId)) {
            throw new ForbiddenException(EventSaleService.OTHER_ORGANIZER);
        }
        return sale;
    }
}
