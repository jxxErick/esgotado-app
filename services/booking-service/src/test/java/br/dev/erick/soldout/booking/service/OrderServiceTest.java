package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A3;
import static br.dev.erick.soldout.booking.model.ModelFixtures.BUYER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.OTHER_CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.heldBy;
import static br.dev.erick.soldout.booking.model.ModelFixtures.overdueHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pistaSeat;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.tuple;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest.TicketChoice;
import br.dev.erick.soldout.booking.dto.OrderExpiredMessage;
import br.dev.erick.soldout.booking.dto.OrderPlacedMessage;
import br.dev.erick.soldout.booking.dto.OrderResponse;
import br.dev.erick.soldout.booking.dto.OrderResponse.Item;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.exception.ConflictException;
import br.dev.erick.soldout.booking.exception.ForbiddenException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.Buyer;
import br.dev.erick.soldout.booking.model.Coupon;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.model.PaymentMethod;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.CouponRepository;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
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
import org.springframework.test.util.ReflectionTestUtils;

class OrderServiceTest {

    private final CustomerOrderRepository orders = mock(CustomerOrderRepository.class);
    private final HoldRepository holds = mock(HoldRepository.class);
    private final EventSeatRepository seats = mock(EventSeatRepository.class);
    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final MessagePublisher messages = mock(MessagePublisher.class);
    private final CouponRepository coupons = mock(CouponRepository.class);
    private final BookingProperties properties = new BookingProperties(
            BookingProperties.SeatLock.POSTGRES,
            Duration.ofMinutes(10),
            Duration.ofSeconds(5),
            200,
            Duration.ofMinutes(30),
            Duration.ofSeconds(15),
            new BigDecimal("0.10"));
    private final PricingService pricing =
            new PricingService(List.of(new HalfPriceRule(), new CouponRule(), new ServiceFeeRule(properties)));
    private final SimpleMeterRegistry registry = new SimpleMeterRegistry();
    private final OrderService service = new OrderService(
            orders,
            holds,
            seats,
            sales,
            pricing,
            new CouponService(coupons, sales, CLOCK),
            messages,
            new BookingMetrics(registry),
            CLOCK);

    private final Hold hold = activeHold(CUSTOMER);

    @BeforeEach
    void aHoldOnA1AndA2() {
        when(holds.findLockedById(hold.getId())).thenReturn(Optional.of(hold));
        when(seats.findByHoldIdOrderByPosition(hold.getId()))
                .thenReturn(List.of(heldBy(pistaSeat(A1, 1), hold.getId()), heldBy(pistaSeat(A2, 2), hold.getId())));
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        when(orders.save(any(CustomerOrder.class))).thenAnswer(call -> {
            CustomerOrder order = call.getArgument(0);
            ReflectionTestUtils.setField(order, "id", UUID.randomUUID());
            return order;
        });
    }

    @Test
    void pricesEachSeatAndSendsTheOrderToPayment() {
        OrderResponse order =
                service.place(BUYER, request(hold, choice(A2, TicketType.HALF), choice(A1, TicketType.FULL)));

        assertThat(order.status()).isEqualTo(OrderStatus.PENDING_PAYMENT);
        assertThat(order.eventTitle()).isEqualTo("Banda X — Turnê 2027");
        assertThat(order.expiresAt()).isEqualTo(hold.getExpiresAt());
        assertThat(order.ticketEmail()).isEqualTo("cliente@example.com");
        assertThat(order.items())
                .extracting(Item::seatId, Item::ticketType, Item::total)
                .containsExactly(
                        tuple(A1, TicketType.FULL, new BigDecimal("198.00")),
                        tuple(A2, TicketType.HALF, new BigDecimal("99.00")));
        assertThat(order.totalAmount()).isEqualByComparingTo("297.00");
        verify(messages)
                .publish(
                        "order.events",
                        order.orderId().toString(),
                        new OrderPlacedMessage(
                                order.orderId(),
                                CUSTOMER,
                                EVENT_ID,
                                new BigDecimal("297.00"),
                                PaymentMethod.PIX,
                                hold.getExpiresAt()));
        assertThat(registry.counter("soldout.orders", "status", "pending_payment")
                        .count())
                .isEqualTo(1);
    }

    @Test
    void takesAUseOfTheCouponAndChargesTheDiscountedPrices() {
        Coupon coupon = coupon("ESGOTADO10", 10, 50);
        when(coupons.findByEventIdAndCode(EVENT_ID, "ESGOTADO10")).thenReturn(Optional.of(coupon));
        when(coupons.takeUse(coupon.getId())).thenReturn(1);

        OrderResponse order = service.place(
                BUYER,
                withCoupon(request(hold, choice(A1, TicketType.FULL), choice(A2, TicketType.HALF)), "esgotado10"));

        // 180 less 10% is 162 plus 16.20 of fee; the meia, 81 plus 8.10
        assertThat(order.items())
                .extracting(Item::seatId, Item::unitPrice, Item::serviceFee)
                .containsExactly(
                        tuple(A1, new BigDecimal("162.00"), new BigDecimal("16.20")),
                        tuple(A2, new BigDecimal("81.00"), new BigDecimal("8.10")));
        assertThat(order.totalAmount()).isEqualByComparingTo("267.30");
        assertThat(order.couponCode()).isEqualTo("ESGOTADO10");
        verify(coupons).takeUse(coupon.getId());
        verify(messages)
                .publish(
                        eq("order.events"),
                        eq(order.orderId().toString()),
                        eq(new OrderPlacedMessage(
                                order.orderId(),
                                CUSTOMER,
                                EVENT_ID,
                                new BigDecimal("267.30"),
                                PaymentMethod.PIX,
                                hold.getExpiresAt())));
    }

    @Test
    void placesNothingWhenTheLastUseWentToAnotherOrder() {
        Coupon coupon = coupon("ULTIMO", 10, 1);
        when(coupons.findByEventIdAndCode(EVENT_ID, "ULTIMO")).thenReturn(Optional.of(coupon));
        when(coupons.takeUse(coupon.getId())).thenReturn(0);

        assertThatThrownBy(() -> service.place(BUYER, withCoupon(bothFull(hold), "ULTIMO")))
                .isInstanceOf(ConflictException.class)
                .hasMessage("O cupom ULTIMO já foi usado todas as vezes.");
        verify(orders, never()).save(any());
        verifyNoInteractions(messages);
    }

    @Test
    void refusesACouponOfAnotherEventBeforeTakingAnything() {
        assertThatThrownBy(() -> service.place(BUYER, withCoupon(bothFull(hold), "DEOUTROSHOW")))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("O cupom DEOUTROSHOW não vale para este evento.");
        verify(coupons, never()).takeUse(any());
        verify(orders, never()).save(any());
    }

    @Test
    void anOrderWithoutACouponTakesNoUse() {
        OrderResponse order = service.place(BUYER, bothFull(hold));

        assertThat(order.couponCode()).isNull();
        verifyNoInteractions(coupons);
    }

    @Test
    void givesBackTheOrderTheHoldAlreadyHas() {
        CustomerOrder earlier = pendingOrder(hold);
        when(orders.findByHoldId(hold.getId())).thenReturn(Optional.of(earlier));

        OrderResponse order = service.place(BUYER, request(hold, choice(A1, TicketType.FULL)));

        assertThat(order.orderId()).isEqualTo(earlier.getId());
        verify(orders, never()).save(any());
        verifyNoInteractions(messages);
    }

    @Test
    void refusesSomeoneElsesHold() {
        assertThatThrownBy(() ->
                        service.place(new Buyer(OTHER_CUSTOMER, null), request(hold, choice(A1, TicketType.FULL))))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Essa reserva é de outra pessoa.");
    }

    @Test
    void refusesAHoldThatEnded() {
        hold.release(NOW);

        assertThatThrownBy(() -> service.place(BUYER, bothFull(hold)))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Essa reserva já foi encerrada.");
    }

    @Test
    void refusesAHoldWhoseTimeRanOut() {
        Hold overdue = overdueHold(CUSTOMER);
        when(holds.findLockedById(overdue.getId())).thenReturn(Optional.of(overdue));

        assertThatThrownBy(() -> service.place(BUYER, bothFull(overdue)))
                .isInstanceOf(ConflictException.class)
                .hasMessage("O tempo da reserva acabou. Escolha os assentos de novo.");
        verifyNoInteractions(messages);
    }

    @Test
    void asksForATicketTypeForEachHeldSeatAndNothingElse() {
        assertThatThrownBy(() -> service.place(BUYER, request(hold, choice(A1, TicketType.FULL))))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Escolha inteira ou meia para cada assento da reserva.");
        assertThatThrownBy(() ->
                        service.place(BUYER, request(hold, choice(A1, TicketType.FULL), choice(A3, TicketType.FULL))))
                .isInstanceOf(BusinessRuleException.class);
        verify(orders, never()).save(any());
    }

    @Test
    void refusesTheSameSeatTwice() {
        assertThatThrownBy(() -> service.place(
                        BUYER,
                        request(
                                hold,
                                choice(A1, TicketType.FULL),
                                choice(A1, TicketType.HALF),
                                choice(A2, TicketType.FULL))))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Cada assento só pode aparecer uma vez.");
    }

    @Test
    void saysWhenTheHoldDoesNotExist() {
        Hold unknown = activeHold(CUSTOMER);

        assertThatThrownBy(() -> service.place(BUYER, bothFull(unknown)))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Reserva não encontrada.");
    }

    @Test
    void onlyTheOwnerSeesAnOrder() {
        CustomerOrder order = pendingOrder(hold);
        when(orders.findWithItemsById(order.getId())).thenReturn(Optional.of(order));

        assertThat(service.get(order.getId(), CUSTOMER).orderId()).isEqualTo(order.getId());
        assertThatThrownBy(() -> service.get(order.getId(), OTHER_CUSTOMER))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Esse pedido é de outra pessoa.");
    }

    @Test
    void anOrderWaitingForPaymentExpiresWithItsHoldAndPaymentHearsIt() {
        CustomerOrder order = pendingOrder(hold);
        when(orders.findByHoldId(hold.getId())).thenReturn(Optional.of(order));

        service.expireWithHold(hold, NOW);

        assertThat(order.getStatus()).isEqualTo(OrderStatus.EXPIRED);
        verify(messages)
                .publish(eq("order.events"), eq(order.getId().toString()), eq(new OrderExpiredMessage(order.getId())));
    }

    @Test
    void anExpiringHoldWithoutAPendingOrderSendsNothing() {
        CustomerOrder confirmed = pendingOrder(hold);
        confirmed.confirm(NOW);
        when(orders.findByHoldId(hold.getId())).thenReturn(Optional.of(confirmed));

        service.expireWithHold(hold, NOW);

        assertThat(confirmed.getStatus()).isEqualTo(OrderStatus.CONFIRMED);
        verifyNoInteractions(messages);
    }

    @Test
    void anExpiredOrderGivesItsCouponUseBack() {
        CustomerOrder pending = pendingOrder(hold);
        ReflectionTestUtils.setField(pending, "couponCode", "ESGOTADO10");
        when(orders.findByHoldId(hold.getId())).thenReturn(Optional.of(pending));

        service.expireWithHold(hold, NOW);

        assertThat(pending.getStatus()).isEqualTo(OrderStatus.EXPIRED);
        verify(coupons).giveBackUse(EVENT_ID, "ESGOTADO10");
    }

    private static Coupon coupon(String code, int percentOff, int maxUses) {
        Coupon coupon = new Coupon(EVENT_ID, code, percentOff, maxUses, NOW);
        ReflectionTestUtils.setField(coupon, "id", UUID.randomUUID());
        return coupon;
    }

    private static CreateOrderRequest withCoupon(CreateOrderRequest request, String couponCode) {
        return new CreateOrderRequest(request.holdId(), request.tickets(), request.paymentMethod(), couponCode);
    }

    private static CreateOrderRequest bothFull(Hold hold) {
        return request(hold, choice(A1, TicketType.FULL), choice(A2, TicketType.FULL));
    }

    private static CreateOrderRequest request(Hold hold, TicketChoice... tickets) {
        return new CreateOrderRequest(hold.getId(), List.of(tickets), PaymentMethod.PIX, null);
    }

    private static TicketChoice choice(UUID seatId, TicketType type) {
        return new TicketChoice(seatId, type);
    }
}
