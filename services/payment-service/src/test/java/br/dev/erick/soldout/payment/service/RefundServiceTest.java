package br.dev.erick.soldout.payment.service;

import static br.dev.erick.soldout.payment.model.PaymentFixtures.AMOUNT;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.CHARGE_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.NOW;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.ORDER_ID;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.approvedPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.awaitingPix;
import static br.dev.erick.soldout.payment.model.PaymentFixtures.paymentProperties;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.payment.MutableClock;
import br.dev.erick.soldout.payment.client.PspClient;
import br.dev.erick.soldout.payment.dto.RefundRequestedMessage;
import br.dev.erick.soldout.payment.exception.PspUnavailableException;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.Refund;
import br.dev.erick.soldout.payment.model.RefundOrder;
import br.dev.erick.soldout.payment.model.RefundReceipt;
import br.dev.erick.soldout.payment.model.RefundStatus;
import br.dev.erick.soldout.payment.repository.PaymentRepository;
import br.dev.erick.soldout.payment.repository.ProcessedMessageRepository;
import br.dev.erick.soldout.payment.repository.RefundRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.support.TransactionOperations;

class RefundServiceTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();
    private static final RefundRequestedMessage REQUEST = new RefundRequestedMessage(ORDER_ID, "ORDER_EXPIRED");

    private final RefundRepository refunds = mock(RefundRepository.class);
    private final PaymentRepository payments = mock(PaymentRepository.class);
    private final ProcessedMessageRepository inbox = mock(ProcessedMessageRepository.class);
    private final PspClient psp = mock(PspClient.class);
    private final MutableClock clock = new MutableClock(NOW);
    private final AtomicReference<Refund> saved = new AtomicReference<>();
    private final RefundService service = new RefundService(
            refunds,
            payments,
            inbox,
            psp,
            new RetryBackoff(paymentProperties()),
            TransactionOperations.withoutTransaction(),
            paymentProperties(),
            clock);

    @Test
    void aRefundRequestOpensTheRefundAndSendsItToTheBank() {
        Payment payment = requestedFor(approvedPix());
        given(psp.refund(any())).willReturn(new RefundReceipt("rf_1"));

        service.refundRequested(MESSAGE_ID, REQUEST);

        Refund refund = saved.get();
        verify(psp).refund(new RefundOrder(refund.getId(), CHARGE_ID));
        assertThat(refund.getPaymentId()).isEqualTo(payment.getId());
        assertThat(refund.getAmount()).isEqualByComparingTo(AMOUNT);
        assertThat(refund.getReason()).isEqualTo("ORDER_EXPIRED");
        assertThat(refund.getStatus()).isEqualTo(RefundStatus.REQUESTED);
        assertThat(refund.getPspRefundId()).isEqualTo("rf_1");
        assertThat(refund.getNextAttemptAt()).isNull();
    }

    @Test
    void aBankThatIsDownLeavesTheRefundForTheRetryJob() {
        requestedFor(approvedPix());
        given(psp.refund(any())).willThrow(new PspUnavailableException("bank down", null));

        service.refundRequested(MESSAGE_ID, REQUEST);

        Refund refund = saved.get();
        assertThat(refund.getPspRefundId()).isNull();
        assertThat(refund.getAttempts()).isEqualTo(1);
        assertThat(refund.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(2));
    }

    @Test
    void onlyAnApprovedPaymentIsRefundedAndOnlyOnce() {
        requestedFor(awaitingPix());
        service.refundRequested(MESSAGE_ID, REQUEST);

        Payment approved = requestedFor(approvedPix());
        given(refunds.existsByPaymentId(approved.getId())).willReturn(true);
        service.refundRequested(MESSAGE_ID, REQUEST);

        verify(refunds, never()).save(any());
        verifyNoInteractions(psp);
    }

    @Test
    void aRepeatedRequestChangesNothing() {
        given(inbox.markProcessed(MESSAGE_ID, "RefundRequested", NOW)).willReturn(0);

        service.refundRequested(MESSAGE_ID, REQUEST);

        verify(payments, never()).findLockedByOrderId(any());
        verifyNoInteractions(psp);
    }

    @Test
    void theRetryJobSendsTheDueRefunds() {
        Payment payment = approvedPix();
        Refund refund = Refund.request(payment, "ORDER_EXPIRED", NOW, NOW);
        given(refunds.lockDue(NOW, 20)).willReturn(List.of(refund));
        given(refunds.findById(refund.getId())).willReturn(Optional.of(refund));
        given(refunds.findLockedById(refund.getId())).willReturn(Optional.of(refund));
        given(payments.findById(payment.getId())).willReturn(Optional.of(payment));
        given(psp.refund(any())).willReturn(new RefundReceipt("rf_2"));

        service.retryDue();

        assertThat(refund.getPspRefundId()).isEqualTo("rf_2");
        assertThat(refund.awaitsSending()).isFalse();
    }

    private Payment requestedFor(Payment payment) {
        given(inbox.markProcessed(MESSAGE_ID, "RefundRequested", NOW)).willReturn(1);
        given(payments.findLockedByOrderId(ORDER_ID)).willReturn(Optional.of(payment));
        given(payments.findById(payment.getId())).willReturn(Optional.of(payment));
        given(refunds.save(any())).willAnswer(invocation -> {
            saved.set(invocation.getArgument(0));
            return saved.get();
        });
        given(refunds.findById(any())).willAnswer(invocation -> Optional.ofNullable(saved.get()));
        given(refunds.findLockedById(any())).willAnswer(invocation -> Optional.ofNullable(saved.get()));
        return payment;
    }
}
