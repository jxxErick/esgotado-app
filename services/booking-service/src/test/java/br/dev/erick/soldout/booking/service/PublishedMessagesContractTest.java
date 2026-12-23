package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.BUYER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.heldBy;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pistaSeat;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.client.KafkaSeatStatusClient;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest.TicketChoice;
import br.dev.erick.soldout.booking.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.OutboxMessage;
import br.dev.erick.soldout.booking.model.PaymentMethod;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.repository.OutboxMessageRepository;
import br.dev.erick.soldout.booking.repository.ProcessedMessageRepository;
import br.dev.erick.soldout.booking.service.pricing.HalfPriceRule;
import br.dev.erick.soldout.contract.MessageContract;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import io.micrometer.tracing.Tracer;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.mockito.ArgumentCaptor;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.test.util.ReflectionTestUtils;
import tools.jackson.databind.json.JsonMapper;

/** The JSON booking sends, through the outbox or on seat.status, follows its contracts (docs/02-design.md §4). */
class PublishedMessagesContractTest {

    private final CustomerOrderRepository orders = mock(CustomerOrderRepository.class);
    private final HoldRepository holds = mock(HoldRepository.class);
    private final EventSeatRepository seats = mock(EventSeatRepository.class);
    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final OutboxMessageRepository outbox = mock(OutboxMessageRepository.class);
    private final CouponService coupons = mock(CouponService.class);
    private final BookingMetrics metrics = new BookingMetrics(new SimpleMeterRegistry());
    private final JsonMapper jsonMapper = JsonMapper.builder().build();
    private final MessagePublisher messages =
            new OutboxMessagePublisher(outbox, jsonMapper, new TraceHandoff(Tracer.NOOP), CLOCK);
    private final OrderService orderService = new OrderService(
            orders,
            holds,
            seats,
            sales,
            new PricingService(List.of(new HalfPriceRule())),
            coupons,
            messages,
            metrics,
            CLOCK);

    private final Hold hold = activeHold(CUSTOMER);
    private final CustomerOrder order = pendingOrder(hold);

    @ParameterizedTest
    @EnumSource
    void orderPlaced(PaymentMethod method) {
        when(holds.findLockedById(hold.getId())).thenReturn(Optional.of(hold));
        when(seats.findByHoldIdOrderByPosition(hold.getId()))
                .thenReturn(List.of(heldBy(pistaSeat(A1, 1), hold.getId())));
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        when(orders.save(any(CustomerOrder.class))).thenAnswer(call -> {
            CustomerOrder placed = call.getArgument(0);
            ReflectionTestUtils.setField(placed, "id", UUID.randomUUID());
            return placed;
        });

        orderService.place(
                BUYER,
                new CreateOrderRequest(hold.getId(), List.of(new TicketChoice(A1, TicketType.HALF)), method, null));

        assertLeftInTheOutbox("OrderPlaced");
    }

    @Test
    void orderExpired() {
        when(orders.findByHoldId(hold.getId())).thenReturn(Optional.of(order));

        orderService.expireWithHold(hold, NOW);

        assertLeftInTheOutbox("OrderExpired");
    }

    @Test
    void refundRequestedForAnExpiredOrder() {
        order.expire(NOW);

        paymentArrives();

        assertLeftInTheOutbox("RefundRequested");
    }

    @Test
    void refundRequestedForACancelledOrder() {
        order.cancel(NOW);

        paymentArrives();

        assertLeftInTheOutbox("RefundRequested");
    }

    @ParameterizedTest
    @EnumSource
    @SuppressWarnings("unchecked")
    void seatsChanged(SeatStatus status) {
        KafkaTemplate<String, String> kafkaTemplate = mock(KafkaTemplate.class);
        when(kafkaTemplate.send(any(ProducerRecord.class))).thenReturn(CompletableFuture.completedFuture(null));

        new KafkaSeatStatusClient(kafkaTemplate, jsonMapper, CLOCK)
                .broadcast(SeatsChangedMessage.of(EVENT_ID, List.of(A1, A2), status));

        ArgumentCaptor<ProducerRecord<String, String>> sent = ArgumentCaptor.captor();
        verify(kafkaTemplate).send(sent.capture());
        assertThat(sent.getValue().headers().lastHeader("message-type").value())
                .isEqualTo("SeatsChanged".getBytes(UTF_8));
        assertThat(MessageContract.of("SeatsChanged").violations(sent.getValue().value()))
                .isEmpty();
    }

    /** The approval of an order that already ended: the money has to go back. */
    private void paymentArrives() {
        ProcessedMessageRepository processedMessages = mock(ProcessedMessageRepository.class);
        when(processedMessages.markProcessed(any(), any(), any())).thenReturn(1);
        when(holds.findLockedByOrderId(order.getId())).thenReturn(Optional.of(hold));
        when(orders.findWithItemsById(order.getId())).thenReturn(Optional.of(order));

        new PaymentResultService(
                        orders,
                        holds,
                        mock(HoldService.class),
                        coupons,
                        mock(TicketService.class),
                        mock(TicketEmailService.class),
                        processedMessages,
                        messages,
                        metrics,
                        CLOCK)
                .approved(
                        UUID.randomUUID(),
                        new PaymentApprovedMessage(order.getId(), UUID.randomUUID(), order.getTotalAmount(), NOW));
    }

    private void assertLeftInTheOutbox(String messageType) {
        ArgumentCaptor<OutboxMessage> sent = ArgumentCaptor.captor();
        verify(outbox).save(sent.capture());
        assertThat(sent.getValue().getMessageType()).isEqualTo(messageType);
        assertThat(MessageContract.of(messageType).violations(sent.getValue().getPayload()))
                .isEmpty();
    }
}
