package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A3;
import static br.dev.erick.soldout.booking.model.ModelFixtures.B1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.B2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.HOLD_DURATION;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.OTHER_CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.WAITING_ROOM;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.camaroteSeat;
import static br.dev.erick.soldout.booking.model.ModelFixtures.heldBy;
import static br.dev.erick.soldout.booking.model.ModelFixtures.overdueHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pistaSeat;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static br.dev.erick.soldout.booking.model.ModelFixtures.saleWithWaitingRoom;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.dto.CreateHoldRequest;
import br.dev.erick.soldout.booking.dto.HoldResponse;
import br.dev.erick.soldout.booking.dto.HoldResponse.AppliedCoupon;
import br.dev.erick.soldout.booking.dto.HoldResponse.HeldSeat;
import br.dev.erick.soldout.booking.dto.HoldResponse.TicketOption;
import br.dev.erick.soldout.booking.exception.ActiveHoldException;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.exception.ConflictException;
import br.dev.erick.soldout.booking.exception.ForbiddenException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.exception.QueuePassException;
import br.dev.erick.soldout.booking.exception.SeatUnavailableException;
import br.dev.erick.soldout.booking.model.Coupon;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.HoldStatus;
import br.dev.erick.soldout.booking.model.SeatClaim;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.CouponRepository;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.service.lock.SeatLockStrategy;
import br.dev.erick.soldout.booking.service.pricing.CouponRule;
import br.dev.erick.soldout.booking.service.pricing.HalfPriceRule;
import br.dev.erick.soldout.booking.service.pricing.ServiceFeeRule;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.InOrder;
import org.springframework.test.util.ReflectionTestUtils;

class HoldServiceTest {

    private static final String KEY = "6a7c1e52-0f0e-4a8e-9a43-1d1e8a0b2c3d";
    /** An event without a waiting room needs no pass. */
    private static final String NO_PASS = null;
    /** The checkout before the buyer types a coupon. */
    private static final String NO_COUPON = null;

    private final HoldRepository holds = mock(HoldRepository.class);
    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final EventSeatRepository seats = mock(EventSeatRepository.class);
    private final SeatLockStrategy seatLock = mock(SeatLockStrategy.class);
    private final SeatStatusPublisher seatStatus = mock(SeatStatusPublisher.class);
    private final CustomerOrderRepository orders = mock(CustomerOrderRepository.class);
    private final OrderService orderService = mock(OrderService.class);
    private final CouponRepository coupons = mock(CouponRepository.class);
    private final BookingProperties properties = new BookingProperties(
            BookingProperties.SeatLock.POSTGRES,
            HOLD_DURATION,
            Duration.ofSeconds(5),
            200,
            Duration.ofMinutes(30),
            Duration.ofSeconds(15),
            new BigDecimal("0.10"));
    private final PricingService pricing =
            new PricingService(List.of(new HalfPriceRule(), new CouponRule(), new ServiceFeeRule(properties)));
    private final QueuePassService queuePasses = new QueuePassService(WAITING_ROOM);
    private final SimpleMeterRegistry registry = new SimpleMeterRegistry();
    private final HoldService service = new HoldService(
            holds,
            sales,
            seats,
            seatLock,
            seatStatus,
            orders,
            orderService,
            pricing,
            new CouponService(coupons, sales, CLOCK),
            queuePasses,
            new BookingMetrics(registry),
            properties,
            CLOCK);

    @BeforeEach
    void onSaleWithAllSeatsOfTheEvent() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        when(seats.countByEventIdAndSeatIdIn(eq(EVENT_ID), anyCollection()))
                .thenAnswer(call -> (long) call.<List<?>>getArgument(1).size());
        when(holds.save(any(Hold.class))).thenAnswer(call -> {
            Hold hold = call.getArgument(0);
            ReflectionTestUtils.setField(hold, "id", UUID.randomUUID());
            return hold;
        });
    }

    @Test
    void holdsTheChosenSeatsForTenMinutesAndAnnouncesThem() {
        when(seats.findByHoldIdOrderByPosition(any()))
                .thenAnswer(call -> List.of(
                        heldBy(pistaSeat(A1, 1), call.getArgument(0)),
                        heldBy(camaroteSeat(B1, 1), call.getArgument(0))));

        HoldResponse hold = service.hold(CUSTOMER, KEY, request(A1, B1), NO_PASS);

        ArgumentCaptor<SeatClaim> claim = ArgumentCaptor.forClass(SeatClaim.class);
        verify(seatLock).hold(claim.capture());
        assertThat(claim.getValue())
                .isEqualTo(new SeatClaim(EVENT_ID, hold.holdId(), List.of(A1, B1), NOW.plus(HOLD_DURATION)));
        verify(seatStatus).publishAfterCommit(EVENT_ID, List.of(A1, B1), SeatStatus.HELD);
        assertThat(hold.status()).isEqualTo(HoldStatus.ACTIVE);
        assertThat(hold.expiresAt()).isEqualTo(NOW.plus(HOLD_DURATION));
        assertThat(hold.seats()).extracting(HeldSeat::seatId).containsExactly(A1, B1);
        assertThat(hold.total()).isEqualByComparingTo("630.00");
        assertThat(registry.counter("soldout.holds", "result", "created").count())
                .isEqualTo(1);
    }

    @Test
    void waitsForTheCustomersOtherRequestsBeforeLookingAtAnything() {
        service.hold(CUSTOMER, KEY, request(A1), NO_PASS);

        InOrder order = inOrder(holds);
        order.verify(holds).lockCustomer(CUSTOMER);
        order.verify(holds).findByCustomerIdAndIdempotencyKey(CUSTOMER, KEY);
    }

    @Test
    void givesBackTheSameHoldForARepeatedIdempotencyKey() {
        Hold earlier = activeHold(CUSTOMER);
        when(holds.findByCustomerIdAndIdempotencyKey(CUSTOMER, KEY)).thenReturn(Optional.of(earlier));

        HoldResponse hold = service.hold(CUSTOMER, KEY, request(A1), NO_PASS);

        assertThat(hold.holdId()).isEqualTo(earlier.getId());
        verifyNoInteractions(seatLock, seatStatus);
        verify(holds, never()).save(any());
    }

    @Test
    void refusesAnEventNotOnSale() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1), NO_PASS))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Não há vendas abertas para esse evento.");
    }

    @Test
    void refusesOnceTheShowHasStarted() {
        EventSale started = sale();
        ReflectionTestUtils.setField(started, "startsAt", NOW);
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(started));

        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1), NO_PASS))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("As vendas deste evento já terminaram.");
    }

    @Test
    void refusesTheSameSeatTwice() {
        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1, A1), NO_PASS))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Cada assento só pode aparecer uma vez.");
    }

    @Test
    void refusesMoreSeatsThanTheEventAllows() {
        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1, A2, A3, B1, B2), NO_PASS))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Neste evento dá para segurar até 4 assentos por vez.");
        verifyNoInteractions(seatLock);
    }

    @Test
    void refusesSeatsOfAnotherEvent() {
        when(seats.countByEventIdAndSeatIdIn(eq(EVENT_ID), anyCollection())).thenReturn(1L);

        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1, UUID.randomUUID()), NO_PASS))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Algum assento escolhido não é deste evento.");
    }

    @Test
    void refusesASecondActiveHoldOnTheSameEventAndSaysWhichOneExists() {
        Hold active = activeHold(CUSTOMER);
        when(holds.findByEventIdAndCustomerIdAndStatus(EVENT_ID, CUSTOMER, HoldStatus.ACTIVE))
                .thenReturn(Optional.of(active));

        assertThatThrownBy(() -> service.hold(CUSTOMER, "another-key", request(A2), NO_PASS))
                .isInstanceOfSatisfying(
                        ActiveHoldException.class,
                        refused -> assertThat(refused.getHoldId()).isEqualTo(active.getId()));
        verifyNoInteractions(seatLock);
    }

    @Test
    void endsAnOverdueHoldTheJobHasNotReachedAndHoldsAgain() {
        Hold overdue = overdueHold(CUSTOMER);
        when(holds.findByEventIdAndCustomerIdAndStatus(EVENT_ID, CUSTOMER, HoldStatus.ACTIVE))
                .thenReturn(Optional.of(overdue));
        when(seatLock.release(EVENT_ID, overdue.getId())).thenReturn(List.of(A3));

        service.hold(CUSTOMER, KEY, request(A1), NO_PASS);

        assertThat(overdue.getStatus()).isEqualTo(HoldStatus.EXPIRED);
        InOrder order = inOrder(seatLock, seatStatus);
        order.verify(seatLock).release(EVENT_ID, overdue.getId());
        order.verify(seatStatus).publishAfterCommit(EVENT_ID, List.of(A3), SeatStatus.AVAILABLE);
        order.verify(seatLock).hold(any(SeatClaim.class));
        order.verify(seatStatus).publishAfterCommit(EVENT_ID, List.of(A1), SeatStatus.HELD);
    }

    @Test
    void announcesNothingWhenSomeoneElseGotASeatFirst() {
        doThrow(new SeatUnavailableException()).when(seatLock).hold(any(SeatClaim.class));

        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1, A2), NO_PASS))
                .isInstanceOf(SeatUnavailableException.class)
                .hasMessage("Alguém acabou de segurar um dos assentos escolhidos. Escolha outros.");
        verifyNoInteractions(seatStatus);
        assertThat(registry.counter("soldout.holds", "result", "refused").count())
                .isEqualTo(1);
        assertThat(registry.counter("soldout.holds", "result", "created").count())
                .isZero();
    }

    @Test
    void anEventWithAWaitingRoomAsksForThePassBeforeHolding() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(saleWithWaitingRoom()));

        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1), NO_PASS))
                .isInstanceOf(QueuePassException.class)
                .hasMessageStartingWith("Este evento tem fila virtual");
        verifyNoInteractions(seatLock, seatStatus);
    }

    @Test
    void holdsWithThePassTheLineGaveThisCustomerForThisEvent() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(saleWithWaitingRoom()));
        String pass = queuePasses.issue(EVENT_ID, CUSTOMER, NOW.plus(WAITING_ROOM.passDuration()));

        HoldResponse hold = service.hold(CUSTOMER, KEY, request(A1), pass);

        assertThat(hold.status()).isEqualTo(HoldStatus.ACTIVE);
        verify(seatLock).hold(any(SeatClaim.class));
    }

    @Test
    void refusesThePassOfSomeoneElseOfAnotherEventOrThatRanOut() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(saleWithWaitingRoom()));
        String someoneElses = queuePasses.issue(EVENT_ID, OTHER_CUSTOMER, NOW.plusSeconds(60));
        String anotherEvents = queuePasses.issue(UUID.randomUUID(), CUSTOMER, NOW.plusSeconds(60));
        String ranOut = queuePasses.issue(EVENT_ID, CUSTOMER, NOW);

        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1), someoneElses))
                .isInstanceOf(QueuePassException.class)
                .hasMessage("Esse passe da fila não vale aqui. Entre na sala de espera deste evento.");
        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1), anotherEvents))
                .isInstanceOf(QueuePassException.class)
                .hasMessage("Esse passe da fila não vale aqui. Entre na sala de espera deste evento.");
        assertThatThrownBy(() -> service.hold(CUSTOMER, KEY, request(A1), ranOut))
                .isInstanceOf(QueuePassException.class)
                .hasMessage("Seu passe da fila venceu. Entre na sala de espera de novo.");
        verifyNoInteractions(seatLock);
    }

    @Test
    void releasingFreesTheSeatsAndAnnouncesThem() {
        Hold hold = activeHold(CUSTOMER);
        when(holds.findLockedById(hold.getId())).thenReturn(Optional.of(hold));
        when(seatLock.release(EVENT_ID, hold.getId())).thenReturn(List.of(A1, A2));

        service.release(hold.getId(), CUSTOMER);

        assertThat(hold.getStatus()).isEqualTo(HoldStatus.RELEASED);
        assertThat(hold.getEndedAt()).isEqualTo(NOW);
        verify(seatStatus).publishAfterCommit(EVENT_ID, List.of(A1, A2), SeatStatus.AVAILABLE);
    }

    @Test
    void aHoldThatBecameAnOrderIsNotReleasedByHand() {
        Hold hold = activeHold(CUSTOMER);
        when(holds.findLockedById(hold.getId())).thenReturn(Optional.of(hold));
        when(orders.existsByHoldId(hold.getId())).thenReturn(true);

        assertThatThrownBy(() -> service.release(hold.getId(), CUSTOMER))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Essa reserva já virou um pedido.");
        assertThat(hold.isActive()).isTrue();
        verifyNoInteractions(seatLock);
    }

    @Test
    void expiringAHoldAlsoExpiresTheOrderWaitingForPayment() {
        Hold overdue = overdueHold(CUSTOMER);
        when(seatLock.release(EVENT_ID, overdue.getId())).thenReturn(List.of(A1));

        service.expire(overdue, NOW);

        assertThat(overdue.getStatus()).isEqualTo(HoldStatus.EXPIRED);
        verify(seatStatus).publishAfterCommit(EVENT_ID, List.of(A1), SeatStatus.AVAILABLE);
        verify(orderService).expireWithHold(overdue, NOW);
    }

    @Test
    void convertingSellsTheSeatsAndAnnouncesThem() {
        Hold hold = activeHold(CUSTOMER);
        when(seatLock.sell(EVENT_ID, hold.getId())).thenReturn(List.of(A1, A2));

        service.convert(hold, NOW);

        assertThat(hold.getStatus()).isEqualTo(HoldStatus.CONVERTED);
        verify(seatStatus).publishAfterCommit(EVENT_ID, List.of(A1, A2), SeatStatus.SOLD);
    }

    @Test
    void aCancelledOrderPutsItsSeatsBackOnSale() {
        Hold hold = activeHold(CUSTOMER);
        when(seatLock.release(EVENT_ID, hold.getId())).thenReturn(List.of(A1));

        service.endWithCancelledOrder(hold, NOW);

        assertThat(hold.getStatus()).isEqualTo(HoldStatus.RELEASED);
        verify(seatStatus).publishAfterCommit(EVENT_ID, List.of(A1), SeatStatus.AVAILABLE);
        verifyNoInteractions(orderService);
    }

    @Test
    void releasingAnEndedHoldIsAConflict() {
        Hold hold = activeHold(CUSTOMER);
        hold.expire(NOW);
        when(holds.findLockedById(hold.getId())).thenReturn(Optional.of(hold));

        assertThatThrownBy(() -> service.release(hold.getId(), CUSTOMER))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Essa reserva já foi encerrada.");
        verifyNoInteractions(seatLock);
    }

    @Test
    void onlyTheOwnerSeesOrReleasesAHold() {
        Hold hold = activeHold(CUSTOMER);
        when(holds.findById(hold.getId())).thenReturn(Optional.of(hold));
        when(holds.findLockedById(hold.getId())).thenReturn(Optional.of(hold));

        assertThatThrownBy(() -> service.get(hold.getId(), OTHER_CUSTOMER, NO_COUPON))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Essa reserva é de outra pessoa.");
        assertThatThrownBy(() -> service.release(hold.getId(), OTHER_CUSTOMER)).isInstanceOf(ForbiddenException.class);
        assertThat(hold.isActive()).isTrue();
    }

    @Test
    void saysWhenTheHoldDoesNotExist() {
        UUID unknown = UUID.randomUUID();

        assertThatThrownBy(() -> service.get(unknown, CUSTOMER, NO_COUPON))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Reserva não encontrada.");
    }

    @Test
    void pricesEachHeldSeatAsInteiraAndMeiaWithTheOrdersOwnRules() {
        Hold hold = activeHold(CUSTOMER);
        when(holds.findById(hold.getId())).thenReturn(Optional.of(hold));
        when(seats.findByHoldIdOrderByPosition(hold.getId()))
                .thenReturn(List.of(heldBy(pistaSeat(A1, 1), hold.getId())));

        HoldResponse view = service.get(hold.getId(), CUSTOMER, NO_COUPON);

        assertThat(view.seats().getFirst().options())
                .containsExactly(
                        new TicketOption(
                                TicketType.FULL,
                                new BigDecimal("180.00"),
                                new BigDecimal("18.00"),
                                new BigDecimal("198.00")),
                        new TicketOption(
                                TicketType.HALF,
                                new BigDecimal("90.00"),
                                new BigDecimal("9.00"),
                                new BigDecimal("99.00")));
    }

    @Test
    void pricesTheOptionsWithTheCouponTheBuyerTypedWithoutTakingAUse() {
        Hold hold = activeHold(CUSTOMER);
        when(holds.findById(hold.getId())).thenReturn(Optional.of(hold));
        when(seats.findByHoldIdOrderByPosition(hold.getId()))
                .thenReturn(List.of(heldBy(pistaSeat(A1, 1), hold.getId())));
        when(coupons.findByEventIdAndCode(EVENT_ID, "ESGOTADO10"))
                .thenReturn(Optional.of(new Coupon(EVENT_ID, "ESGOTADO10", 10, 50, NOW)));

        HoldResponse view = service.get(hold.getId(), CUSTOMER, " esgotado10");

        assertThat(view.coupon()).isEqualTo(new AppliedCoupon("ESGOTADO10", 10));
        assertThat(view.seats().getFirst().options())
                .containsExactly(
                        new TicketOption(
                                TicketType.FULL,
                                new BigDecimal("162.00"),
                                new BigDecimal("16.20"),
                                new BigDecimal("178.20")),
                        new TicketOption(
                                TicketType.HALF,
                                new BigDecimal("81.00"),
                                new BigDecimal("8.10"),
                                new BigDecimal("89.10")));
        // The seat's own price stays the sector's
        assertThat(view.total()).isEqualByComparingTo("180.00");
        verify(coupons, never()).save(any());
    }

    @Test
    void saysWhenTheCouponIsNotOfThisEventOrHasNoUsesLeft() {
        Hold hold = activeHold(CUSTOMER);
        when(holds.findById(hold.getId())).thenReturn(Optional.of(hold));
        Coupon usedUp = new Coupon(EVENT_ID, "ULTIMOS", 20, 2, NOW);
        ReflectionTestUtils.setField(usedUp, "used", 2);
        when(coupons.findByEventIdAndCode(EVENT_ID, "ULTIMOS")).thenReturn(Optional.of(usedUp));

        assertThatThrownBy(() -> service.get(hold.getId(), CUSTOMER, "outroevento"))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("O cupom OUTROEVENTO não vale para este evento.");
        assertThatThrownBy(() -> service.get(hold.getId(), CUSTOMER, "ultimos"))
                .isInstanceOf(ConflictException.class)
                .hasMessage("O cupom ULTIMOS já foi usado todas as vezes.");
    }

    @Test
    void anEndedHoldShowsNoSeats() {
        Hold hold = activeHold(CUSTOMER);
        hold.release(NOW);
        when(holds.findById(hold.getId())).thenReturn(Optional.of(hold));

        HoldResponse view = service.get(hold.getId(), CUSTOMER, NO_COUPON);

        assertThat(view.status()).isEqualTo(HoldStatus.RELEASED);
        assertThat(view.seats()).isEmpty();
        assertThat(view.total()).isEqualTo(BigDecimal.ZERO);
    }

    private static CreateHoldRequest request(UUID... seatIds) {
        return new CreateHoldRequest(EVENT_ID, List.of(seatIds));
    }
}
