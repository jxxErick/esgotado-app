package br.dev.erick.soldout.payment.service;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.AMOUNT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CHARGE_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CUSTOMER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.EVENT_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.EXPIRES_AT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.ORDER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.PIX_CODE;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.approvedPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.awaitingPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.paymentProperties;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.pendingPayment;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.payment.MutableClock;
import br.dev.erick.soldout.payment.dto.OrderExpiredMessage;
import br.dev.erick.soldout.payment.dto.OrderPlacedMessage;
import br.dev.erick.soldout.payment.dto.PaymentResponse;
import br.dev.erick.soldout.payment.exception.ForbiddenException;
import br.dev.erick.soldout.payment.exception.NotFoundException;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.model.PaymentStatus;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.repository.ProcessedMessageRepository;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.Tracer;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.transaction.support.TransactionOperations;

class PaymentServiceTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();
    private static final OrderPlacedMessage PLACED =
            new OrderPlacedMessage(ORDER_ID, CUSTOMER_ID, EVENT_ID, AMOUNT, PaymentMethod.PIX, EXPIRES_AT);

    private final PaymentRepository payments = mock(PaymentRepository.class);
    private final ProcessedMessageRepository inbox = mock(ProcessedMessageRepository.class);
    private final ChargeService charges = mock(ChargeService.class);
    private final MutableClock clock = new MutableClock(NOW);
    private final Tracer tracer = TestTracing.tracer();
    private final PaymentService service = new PaymentService(
            payments,
            inbox,
            charges,
            TransactionOperations.withoutTransaction(),
            new TraceHandoff(tracer),
            paymentProperties(),
            clock);

    @Test
    void aPlacedOrderGetsAPendingPaymentAndThenItsCharge() {
        given(inbox.markProcessed(MESSAGE_ID, "OrderPlaced", NOW)).willReturn(1);
        given(payments.save(any())).willAnswer(invocation -> invocation.getArgument(0));

        service.orderPlaced(MESSAGE_ID, PLACED);

        Payment saved = saved();
        assertThat(saved.getOrderId()).isEqualTo(ORDER_ID);
        assertThat(saved.getCustomerId()).isEqualTo(CUSTOMER_ID);
        assertThat(saved.getAmount()).isEqualByComparingTo(AMOUNT);
        assertThat(saved.getMethod()).isEqualTo(PaymentMethod.PIX);
        assertThat(saved.getStatus()).isEqualTo(PaymentStatus.PENDING);
        assertThat(saved.getExpiresAt()).isEqualTo(EXPIRES_AT);
        // The retry job keeps away while the first attempt runs
        assertThat(saved.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(30));
        verify(charges).charge(saved.getId());
    }

    @Test
    void thePaymentKeepsTheTraceOfTheOrderForTheRetries() {
        given(inbox.markProcessed(MESSAGE_ID, "OrderPlaced", NOW)).willReturn(1);
        given(payments.save(any())).willAnswer(invocation -> invocation.getArgument(0));
        Span read = tracer.nextSpan().name("order.events process").start();

        try (Tracer.SpanInScope scope = tracer.withSpan(read)) {
            service.orderPlaced(MESSAGE_ID, PLACED);
        } finally {
            read.end();
        }

        assertThat(saved().getTraceparent())
                .isEqualTo(
                        "00-" + read.context().traceId() + "-" + read.context().spanId() + "-01");
    }

    @Test
    void theSameOrderTwiceGetsOnePayment() {
        given(inbox.markProcessed(MESSAGE_ID, "OrderPlaced", NOW)).willReturn(0);
        UUID otherMessage = UUID.randomUUID();
        given(inbox.markProcessed(otherMessage, "OrderPlaced", NOW)).willReturn(1);
        given(payments.existsByOrderId(ORDER_ID)).willReturn(true);

        service.orderPlaced(MESSAGE_ID, PLACED);
        service.orderPlaced(otherMessage, PLACED);

        verify(payments, never()).save(any());
        verifyNoInteractions(charges);
    }

    @Test
    void anOrderReadAfterItsTimeRanOutIsNeverCharged() {
        given(inbox.markProcessed(MESSAGE_ID, "OrderPlaced", NOW)).willReturn(1);
        given(payments.save(any())).willAnswer(invocation -> invocation.getArgument(0));

        service.orderPlaced(
                MESSAGE_ID,
                new OrderPlacedMessage(
                        ORDER_ID, CUSTOMER_ID, EVENT_ID, AMOUNT, PaymentMethod.PIX, NOW.minusSeconds(1)));

        assertThat(saved().getStatus()).isEqualTo(PaymentStatus.EXPIRED);
        verifyNoInteractions(charges);
    }

    @Test
    void anExpiredOrderCancelsItsChargeAtTheBank() {
        Payment payment = awaitingPix();
        expiring(payment);

        service.orderExpired(MESSAGE_ID, new OrderExpiredMessage(ORDER_ID));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.CANCELLED);
        verify(charges).cancel(CHARGE_ID);
    }

    @Test
    void anExpiredOrderWithoutAChargeJustStopsCharging() {
        Payment payment = pendingPayment(PaymentMethod.PIX);
        expiring(payment);

        service.orderExpired(MESSAGE_ID, new OrderExpiredMessage(ORDER_ID));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.EXPIRED);
        verify(charges, never()).cancel(any());
    }

    @Test
    void anApprovedPaymentStaysApprovedForTheRefund() {
        Payment payment = approvedPix();
        expiring(payment);

        service.orderExpired(MESSAGE_ID, new OrderExpiredMessage(ORDER_ID));

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.APPROVED);
        verify(charges, never()).cancel(any());
    }

    @Test
    void aRepeatedOrderExpiredChangesNothing() {
        given(inbox.markProcessed(MESSAGE_ID, "OrderExpired", NOW)).willReturn(0);

        service.orderExpired(MESSAGE_ID, new OrderExpiredMessage(ORDER_ID));

        verify(payments, never()).findLockedByOrderId(any());
        verifyNoInteractions(charges);
    }

    @Test
    void showsThePaymentToItsOwnerOnly() {
        given(payments.findByOrderId(ORDER_ID)).willReturn(Optional.of(awaitingPix()));

        PaymentResponse response = service.get(ORDER_ID, CUSTOMER_ID);

        assertThat(response.status()).isEqualTo(PaymentStatus.AWAITING_PAYMENT);
        assertThat(response.pixCopyPaste()).isEqualTo(PIX_CODE);
        assertThatThrownBy(() -> service.get(ORDER_ID, UUID.randomUUID()))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Esse pagamento é de outra pessoa.");
        assertThatThrownBy(() -> service.get(UUID.randomUUID(), CUSTOMER_ID))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Pagamento não encontrado.");
    }

    private void expiring(Payment payment) {
        given(inbox.markProcessed(MESSAGE_ID, "OrderExpired", NOW)).willReturn(1);
        given(payments.findLockedByOrderId(ORDER_ID)).willReturn(Optional.of(payment));
    }

    private Payment saved() {
        ArgumentCaptor<Payment> saved = ArgumentCaptor.forClass(Payment.class);
        verify(payments).save(saved.capture());
        return saved.getValue();
    }
}
