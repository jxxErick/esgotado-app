package br.dev.erick.soldout.payment.service;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.AMOUNT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CHARGE_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CUSTOMER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.EXPIRES_AT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.ORDER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.PIX_CODE;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.awaitingPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.paymentProperties;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.pendingPayment;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.mockito.BDDMockito.willAnswer;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.payment.MutableClock;
import br.dev.erick.soldout.payment.client.PspClient;
import br.dev.erick.soldout.payment.exception.PspRejectedException;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import br.dev.erick.soldout.payment.model.CancelOutcome;
import br.dev.erick.soldout.payment.model.ChargeOrder;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.model.PaymentStatus;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.service.method.CardPaymentHandler;
import br.dev.erick.soldout.payment.service.method.PaymentMethodHandler;
import br.dev.erick.soldout.payment.service.method.PixPaymentHandler;
import io.micrometer.tracing.Tracer;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.transaction.support.TransactionOperations;

class ChargeServiceTest {

    private final PaymentRepository payments = mock(PaymentRepository.class);
    private final PspClient psp = mock(PspClient.class);
    private final MutableClock clock = new MutableClock(NOW);
    private final Tracer tracer = TestTracing.tracer();
    private final ChargeService service = service(List.of(new PixPaymentHandler(psp), new CardPaymentHandler(psp)));

    @Test
    void aPixChargeCarriesTheOrdersDeadlineAndBringsTheCode() {
        Payment payment = stored(pendingPayment(PaymentMethod.PIX));
        given(psp.createCharge(any())).willReturn(new CreatedCharge(CHARGE_ID, PIX_CODE));

        service.charge(payment.getId());

        assertThat(sentOrder())
                .isEqualTo(
                        new ChargeOrder(payment.getId(), ORDER_ID.toString(), AMOUNT, PaymentMethod.PIX, EXPIRES_AT));
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.AWAITING_PAYMENT);
        assertThat(payment.getPixCopyPaste()).isEqualTo(PIX_CODE);
        assertThat(payment.getNextAttemptAt()).isNull();
    }

    @Test
    void aRetryJoinsTheTraceOfTheOrderThatAskedForTheCharge() {
        Payment payment = stored(pendingPayment(PaymentMethod.CARD));
        payment.keepTrace("00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-01");
        List<String> askedIn = new ArrayList<>();
        given(psp.createCharge(any())).willAnswer(call -> {
            askedIn.add(tracer.currentTraceContext().context().traceId());
            return new CreatedCharge(CHARGE_ID, null);
        });

        service.charge(payment.getId());

        assertThat(askedIn).containsExactly("0af7651916cd43dd8448eb211c80319c");
        assertThat(tracer.currentTraceContext().context()).isNull();
    }

    @Test
    void aCardChargeSendsNoDeadline() {
        Payment payment = stored(pendingPayment(PaymentMethod.CARD));
        given(psp.createCharge(any())).willReturn(new CreatedCharge(CHARGE_ID, null));

        service.charge(payment.getId());

        assertThat(sentOrder().expiresAt()).isNull();
        assertThat(sentOrder().method()).isEqualTo(PaymentMethod.CARD);
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.AWAITING_PAYMENT);
    }

    @Test
    void aBankThatIsDownLeavesThePaymentForTheRetryJobWithLongerPauses() {
        Payment payment = stored(pendingPayment(PaymentMethod.PIX));
        given(psp.createCharge(any())).willThrow(new PspUnavailableException("bank down", null));

        service.charge(payment.getId());

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.PENDING);
        assertThat(payment.getAttempts()).isEqualTo(1);
        assertThat(payment.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(2));

        clock.advance(Duration.ofSeconds(2));
        service.charge(payment.getId());

        assertThat(payment.getAttempts()).isEqualTo(2);
        assertThat(payment.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(2 + 4));
    }

    @Test
    void aRefusedChargeIsAlsoTriedAgainLater() {
        Payment payment = stored(pendingPayment(PaymentMethod.PIX));
        given(psp.createCharge(any())).willThrow(new PspRejectedException(401, "wrong key", null));

        service.charge(payment.getId());

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.PENDING);
        assertThat(payment.getAttempts()).isEqualTo(1);
    }

    @Test
    void givesUpWhenTheOrdersTimeRunsOutWithTheBankStillDown() {
        Payment payment = stored(pendingPayment(PaymentMethod.PIX));
        given(psp.createCharge(any())).willThrow(new PspUnavailableException("bank down", null));
        clock.advance(Duration.ofMinutes(10));

        service.charge(payment.getId());

        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.EXPIRED);
        assertThat(payment.getNextAttemptAt()).isNull();
    }

    @Test
    void cancelsAChargeTheOrderStoppedWantingWhileTheBankCreatedIt() {
        Payment payment = stored(pendingPayment(PaymentMethod.PIX));
        willAnswer(invocation -> {
                    payment.expire(NOW.plusSeconds(1));
                    return new CreatedCharge(CHARGE_ID, PIX_CODE);
                })
                .given(psp)
                .createCharge(any());

        service.charge(payment.getId());

        verify(psp).cancelCharge(CHARGE_ID);
        assertThat(payment.getStatus()).isEqualTo(PaymentStatus.EXPIRED);
        assertThat(payment.getPspChargeId()).isEqualTo(CHARGE_ID);
    }

    @Test
    void neverCallsTheBankForAPaymentThatHasItsCharge() {
        Payment payment = stored(awaitingPix());

        service.charge(payment.getId());

        verifyNoInteractions(psp);
    }

    @Test
    void theRetryJobChargesWhatIsDueAndExpiresWhatRanOutOfTime() {
        Payment due = stored(pendingPayment(PaymentMethod.PIX));
        Payment late = stored(Payment.register(
                UUID.randomUUID(),
                CUSTOMER_ID,
                AMOUNT,
                PaymentMethod.PIX,
                NOW.minusSeconds(1),
                NOW.minus(Duration.ofMinutes(10)),
                NOW.minus(Duration.ofMinutes(10))));
        given(payments.lockDueCharges(NOW, 20)).willReturn(List.of(due, late));
        given(psp.createCharge(any())).willReturn(new CreatedCharge(CHARGE_ID, PIX_CODE));

        service.retryDue();

        assertThat(due.getStatus()).isEqualTo(PaymentStatus.AWAITING_PAYMENT);
        assertThat(late.getStatus()).isEqualTo(PaymentStatus.EXPIRED);
        verify(psp).createCharge(any());
    }

    @Test
    void aCancelTheBankCannotDoIsLeftToTheWebhooks() {
        given(psp.cancelCharge(CHARGE_ID)).willReturn(CancelOutcome.ALREADY_PAID);
        given(psp.cancelCharge("ch_down")).willThrow(new PspUnavailableException("bank down", null));

        assertThatCode(() -> service.cancel(CHARGE_ID)).doesNotThrowAnyException();
        assertThatCode(() -> service.cancel("ch_down")).doesNotThrowAnyException();
        verify(payments, never()).findLockedById(any());
    }

    @Test
    void everyMethodNeedsExactlyOneHandler() {
        assertThatThrownBy(() -> service(List.of(new PixPaymentHandler(psp))))
                .isInstanceOf(IllegalStateException.class)
                .hasMessage("No handler for CARD");
        assertThatThrownBy(() -> service(
                        List.of(new PixPaymentHandler(psp), new PixPaymentHandler(psp), new CardPaymentHandler(psp))))
                .isInstanceOf(IllegalStateException.class)
                .hasMessage("Two handlers for PIX");
    }

    private ChargeService service(List<PaymentMethodHandler> handlers) {
        return new ChargeService(
                payments,
                handlers,
                psp,
                new RetryBackoff(paymentProperties()),
                TransactionOperations.withoutTransaction(),
                new TraceHandoff(tracer),
                paymentProperties(),
                clock);
    }

    private Payment stored(Payment payment) {
        given(payments.findById(payment.getId())).willReturn(Optional.of(payment));
        given(payments.findLockedById(payment.getId())).willReturn(Optional.of(payment));
        return payment;
    }

    private ChargeOrder sentOrder() {
        ArgumentCaptor<ChargeOrder> order = ArgumentCaptor.forClass(ChargeOrder.class);
        verify(psp).createCharge(order.capture());
        return order.getValue();
    }
}
