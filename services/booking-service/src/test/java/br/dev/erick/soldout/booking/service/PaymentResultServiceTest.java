package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.booking.dto.PaymentDeclinedMessage;
import br.dev.erick.soldout.booking.dto.PaymentRefundedMessage;
import br.dev.erick.soldout.booking.dto.RefundRequestedMessage;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.repository.ProcessedMessageRepository;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.InOrder;
import org.springframework.test.util.ReflectionTestUtils;

class PaymentResultServiceTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();
    private static final UUID PAYMENT_ID = UUID.randomUUID();

    private final CustomerOrderRepository orders = mock(CustomerOrderRepository.class);
    private final HoldRepository holds = mock(HoldRepository.class);
    private final HoldService holdService = mock(HoldService.class);
    private final CouponService coupons = mock(CouponService.class);
    private final TicketService tickets = mock(TicketService.class);
    private final TicketEmailService ticketEmails = mock(TicketEmailService.class);
    private final ProcessedMessageRepository processedMessages = mock(ProcessedMessageRepository.class);
    private final MessagePublisher messages = mock(MessagePublisher.class);
    private final SimpleMeterRegistry registry = new SimpleMeterRegistry();
    private final PaymentResultService service = new PaymentResultService(
            orders,
            holds,
            holdService,
            coupons,
            tickets,
            ticketEmails,
            processedMessages,
            messages,
            new BookingMetrics(registry),
            CLOCK);

    private final Hold hold = activeHold(CUSTOMER);
    private final CustomerOrder order = pendingOrder(hold);

    @BeforeEach
    void aNewMessageForAnOrderWaitingForPayment() {
        when(processedMessages.markProcessed(any(), any(), any())).thenReturn(1);
        when(holds.findLockedByOrderId(order.getId())).thenReturn(Optional.of(hold));
        when(orders.findWithItemsById(order.getId())).thenReturn(Optional.of(order));
    }

    @Test
    void aPaymentInTimeConfirmsSellsAndIssuesTheTickets() {
        service.approved(MESSAGE_ID, approved());

        assertThat(order.getStatus()).isEqualTo(OrderStatus.CONFIRMED);
        assertThat(order.getConfirmedAt()).isEqualTo(NOW);
        verify(holdService).convert(hold, NOW);
        verify(tickets).issue(order, NOW);
        verify(ticketEmails).queue(order, NOW);
        verifyNoInteractions(messages);
        assertThat(registry.counter("soldout.orders", "status", "confirmed").count())
                .isEqualTo(1);
    }

    @Test
    void locksTheHoldBeforeReadingTheOrder() {
        service.approved(MESSAGE_ID, approved());

        InOrder lockOrder = inOrder(processedMessages, holds, orders);
        lockOrder.verify(processedMessages).markProcessed(MESSAGE_ID, "PaymentApproved", NOW);
        lockOrder.verify(holds).findLockedByOrderId(order.getId());
        lockOrder.verify(orders).findWithItemsById(order.getId());
    }

    @Test
    void aPaymentAfterTheOrderExpiredGoesBack() {
        order.expire(NOW);

        service.approved(MESSAGE_ID, approved());

        assertThat(order.getStatus()).isEqualTo(OrderStatus.REFUND_PENDING);
        verify(messages)
                .publish(
                        eq("order.events"),
                        eq(order.getId().toString()),
                        eq(new RefundRequestedMessage(order.getId(), "ORDER_EXPIRED")));
        verifyNoInteractions(holdService, tickets, ticketEmails);
    }

    @Test
    void aRepeatedMessageChangesNothing() {
        when(processedMessages.markProcessed(any(), any(), any())).thenReturn(0);

        service.approved(MESSAGE_ID, approved());

        assertThat(order.getStatus()).isEqualTo(OrderStatus.PENDING_PAYMENT);
        verifyNoInteractions(holds, orders, holdService, tickets, messages);
    }

    @Test
    void aSecondApprovalForAConfirmedOrderChangesNothing() {
        order.confirm(NOW);

        service.approved(UUID.randomUUID(), approved());

        assertThat(order.getStatus()).isEqualTo(OrderStatus.CONFIRMED);
        verifyNoInteractions(holdService, tickets, messages);
    }

    @Test
    void aResultForAnUnknownOrderIsDropped() {
        UUID unknown = UUID.randomUUID();

        service.approved(MESSAGE_ID, new PaymentApprovedMessage(unknown, PAYMENT_ID, BigDecimal.TEN, NOW));

        verifyNoInteractions(holdService, tickets, messages);
    }

    @Test
    void aDeclinedCardCancelsTheOrderAndFreesTheSeats() {
        service.declined(MESSAGE_ID, new PaymentDeclinedMessage(order.getId(), PAYMENT_ID, "CARD_DECLINED"));

        assertThat(order.getStatus()).isEqualTo(OrderStatus.CANCELLED);
        verify(holdService).endWithCancelledOrder(hold, NOW);
    }

    @Test
    void aDeclinedCardGivesTheCouponUseBack() {
        ReflectionTestUtils.setField(order, "couponCode", "ESGOTADO10");

        service.declined(MESSAGE_ID, new PaymentDeclinedMessage(order.getId(), PAYMENT_ID, "CARD_DECLINED"));

        verify(coupons).giveBack(EVENT_ID, "ESGOTADO10");
    }

    @Test
    void aDeclineAfterTheOrderEndedChangesNothing() {
        order.expire(NOW);

        service.declined(MESSAGE_ID, new PaymentDeclinedMessage(order.getId(), PAYMENT_ID, "CARD_DECLINED"));

        assertThat(order.getStatus()).isEqualTo(OrderStatus.EXPIRED);
        verifyNoInteractions(holdService, coupons);
    }

    @Test
    void theRefundClosesTheOrder() {
        order.expire(NOW);
        order.requestRefund(NOW);

        service.refunded(
                MESSAGE_ID, new PaymentRefundedMessage(order.getId(), PAYMENT_ID, order.getTotalAmount(), NOW));

        assertThat(order.getStatus()).isEqualTo(OrderStatus.REFUNDED);
    }

    @Test
    void aRefundForAnOrderThatDidNotAskForOneChangesNothing() {
        service.refunded(
                MESSAGE_ID, new PaymentRefundedMessage(order.getId(), PAYMENT_ID, order.getTotalAmount(), NOW));

        assertThat(order.getStatus()).isEqualTo(OrderStatus.PENDING_PAYMENT);
    }

    private PaymentApprovedMessage approved() {
        return new PaymentApprovedMessage(order.getId(), PAYMENT_ID, order.getTotalAmount(), NOW);
    }
}
