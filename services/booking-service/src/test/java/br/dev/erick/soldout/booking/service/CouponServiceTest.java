package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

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
import java.time.Duration;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class CouponServiceTest {

    private final CouponRepository coupons = mock(CouponRepository.class);
    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final CouponService service = new CouponService(coupons, sales, CLOCK);

    @Test
    void keepsTheCodeInCapitalsWithoutTheSpacesAround() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        when(coupons.save(any(Coupon.class))).thenAnswer(call -> call.getArgument(0));

        CouponResponse coupon = service.create(EVENT_ID, ORGANIZER, new CreateCouponRequest(" esgotado10 ", 10, 50));

        assertThat(coupon).isEqualTo(new CouponResponse("ESGOTADO10", 10, 50, 0, NOW));
        verify(coupons).existsByEventIdAndCode(EVENT_ID, "ESGOTADO10");
    }

    @Test
    void refusesASecondCouponWithTheSameCode() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        when(coupons.existsByEventIdAndCode(EVENT_ID, "ESGOTADO10")).thenReturn(true);

        assertThatThrownBy(() -> service.create(EVENT_ID, ORGANIZER, new CreateCouponRequest("Esgotado10", 20, 5)))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Este evento já tem o cupom ESGOTADO10.");
        verify(coupons, never()).save(any());
    }

    @Test
    void refusesAfterTheShowStarted() {
        EventSale sale = sale();
        CouponService later =
                new CouponService(coupons, sales, Clock.fixed(NOW.plus(Duration.ofDays(100)), ZoneOffset.UTC));
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale));

        assertThatThrownBy(() -> later.create(EVENT_ID, ORGANIZER, new CreateCouponRequest("TARDE", 10, 5)))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("As vendas deste evento já terminaram.");
        verifyNoInteractions(coupons);
    }

    @Test
    void letsOnlyTheEventsOwnOrganizerCreateAndSeeCoupons() {
        UUID otherOrganizer = UUID.randomUUID();
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));

        assertThatThrownBy(() -> service.create(EVENT_ID, otherOrganizer, new CreateCouponRequest("ALHEIO", 10, 5)))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Esse evento é de outro organizador.");
        assertThatThrownBy(() -> service.list(EVENT_ID, otherOrganizer)).isInstanceOf(ForbiddenException.class);
        verifyNoInteractions(coupons);
    }

    @Test
    void needsTheSalesOfTheEventOpen() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.create(EVENT_ID, ORGANIZER, new CreateCouponRequest("CEDO", 10, 5)))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Não há vendas abertas para esse evento.");
        verifyNoInteractions(coupons);
    }

    @Test
    void aBlankCodeMeansNoCoupon() {
        assertThat(service.usable(EVENT_ID, null)).isEmpty();
        assertThat(service.usable(EVENT_ID, "  ")).isEmpty();
        verifyNoInteractions(coupons);
    }

    @Test
    void listsTheCouponsWithTheUsesTaken() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        Coupon first = new Coupon(EVENT_ID, "PRIMEIRO", 10, 100, NOW);
        Coupon second = new Coupon(EVENT_ID, "SEGUNDO", 25, 3, NOW.plusSeconds(60));
        when(coupons.findByEventIdOrderByCreatedAtAsc(EVENT_ID)).thenReturn(List.of(first, second));

        assertThat(service.list(EVENT_ID, ORGANIZER))
                .containsExactly(
                        new CouponResponse("PRIMEIRO", 10, 100, 0, NOW),
                        new CouponResponse("SEGUNDO", 25, 3, 0, NOW.plusSeconds(60)));
    }
}
