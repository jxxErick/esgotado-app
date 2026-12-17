package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A3;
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
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.model.PaymentMethod;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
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
    private final BookingProperties properties = new BookingProperties(
            BookingProperties.SeatLock.POSTGRES,
            Duration.ofMinutes(10),
            Duration.ofSeconds(5),
            200,
            Duration.ofMinutes(30),
            Duration.ofSeconds(15),
            new BigDecimal("0.10"));
    private final PricingService pricing =
            new PricingService(List.of(new HalfPriceRule(), new ServiceFeeRule(properties)));
    private final SimpleMeterRegistry registry = new SimpleMeterRegistry();
    private final OrderService service =
            new OrderService(orders, holds, seats, sales, pricing, messages, new BookingMetrics(registry), CLOCK);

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
                service.place(CUSTOMER, request(hold, choice(A2, TicketType.HALF), choice(A1, TicketType.FULL)));

        assertThat(order.status()).isEqualTo(OrderStatus.PENDING_PAYMENT);
        assertThat(order.eventTitle()).isEqualTo("Banda X — Turnê 2027");
        assertThat(order.expiresAt()).isEqualTo(hold.getExpiresAt());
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
    void givesBackTheOrderTheHoldAlreadyHas() {
        CustomerOrder earlier = pendingOrder(hold);
        when(orders.findByHoldId(hold.getId())).thenReturn(Optional.of(earlier));

        OrderResponse order = service.place(CUSTOMER, request(hold, choice(A1, TicketType.FULL)));

        assertThat(order.orderId()).isEqualTo(earlier.getId());
        verify(orders, never()).save(any());
        verifyNoInteractions(messages);
    }

    @Test
    void refusesSomeoneElsesHold() {
        assertThatThrownBy(() -> service.place(OTHER_CUSTOMER, request(hold, choice(A1, TicketType.FULL))))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Essa reserva é de outra pessoa.");
    }

    @Test
    void refusesAHoldThatEnded() {
        hold.release(NOW);

        assertThatThrownBy(() -> service.place(CUSTOMER, bothFull(hold)))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Essa reserva já foi encerrada.");
    }

    @Test
    void refusesAHoldWhoseTimeRanOut() {
        Hold overdue = overdueHold(CUSTOMER);
        when(holds.findLockedById(overdue.getId())).thenReturn(Optional.of(overdue));

        assertThatThrownBy(() -> service.place(CUSTOMER, bothFull(overdue)))
                .isInstanceOf(ConflictException.class)
                .hasMessage("O tempo da reserva acabou. Escolha os assentos de novo.");
        verifyNoInteractions(messages);
    }

    @Test
    void asksForATicketTypeForEachHeldSeatAndNothingElse() {
        assertThatThrownBy(() -> service.place(CUSTOMER, request(hold, choice(A1, TicketType.FULL))))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Escolha inteira ou meia para cada assento da reserva.");
        assertThatThrownBy(() -> service.place(
                        CUSTOMER, request(hold, choice(A1, TicketType.FULL), choice(A3, TicketType.FULL))))
                .isInstanceOf(BusinessRuleException.class);
        verify(orders, never()).save(any());
    }

    @Test
    void refusesTheSameSeatTwice() {
        assertThatThrownBy(() -> service.place(
                        CUSTOMER,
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

        assertThatThrownBy(() -> service.place(CUSTOMER, bothFull(unknown)))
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

    private static CreateOrderRequest bothFull(Hold hold) {
        return request(hold, choice(A1, TicketType.FULL), choice(A2, TicketType.FULL));
    }

    private static CreateOrderRequest request(Hold hold, TicketChoice... tickets) {
        return new CreateOrderRequest(hold.getId(), List.of(tickets), PaymentMethod.PIX);
    }

    private static TicketChoice choice(UUID seatId, TicketType type) {
        return new TicketChoice(seatId, type);
    }
}
