package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.TICKET_EMAIL;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static br.dev.erick.soldout.booking.model.ModelFixtures.ticket;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.MutableClock;
import br.dev.erick.soldout.booking.client.EmailClient;
import br.dev.erick.soldout.booking.exception.EmailDeliveryException;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Email;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.model.TicketEmail;
import br.dev.erick.soldout.booking.model.TicketEmailStatus;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.TicketEmailRepository;
import br.dev.erick.soldout.booking.repository.TicketRepository;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.Tracer;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.IntStream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.support.SimpleTransactionStatus;
import org.springframework.transaction.support.TransactionCallback;
import org.springframework.transaction.support.TransactionOperations;

class TicketEmailServiceTest {

    private final TicketEmailRepository emails = mock(TicketEmailRepository.class);
    private final CustomerOrderRepository orders = mock(CustomerOrderRepository.class);
    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final TicketRepository tickets = mock(TicketRepository.class);
    private final TicketEmailWriter writer = mock(TicketEmailWriter.class);
    private final EmailClient client = mock(EmailClient.class);
    private final WatchedTransactions transactions = new WatchedTransactions();
    private final Tracer tracer = TestTracing.tracer();
    private final MutableClock clock = new MutableClock(NOW);
    private final TicketEmailService service = new TicketEmailService(
            emails,
            orders,
            sales,
            tickets,
            writer,
            client,
            new RetryBackoff(TICKET_EMAIL),
            transactions,
            new TraceHandoff(tracer),
            TICKET_EMAIL,
            clock);

    private final EventSale sale = sale();

    @BeforeEach
    void theSale() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale));
    }

    @Test
    void aConfirmedOrderGetsItsEmailInLineAndNothingIsSentYet() {
        CustomerOrder order = pendingOrder(activeHold(CUSTOMER));
        Span approval = tracer.nextSpan().name("payment.events process").start();
        try (Tracer.SpanInScope scope = tracer.withSpan(approval)) {
            service.queue(order, NOW);
        }

        ArgumentCaptor<TicketEmail> queued = ArgumentCaptor.captor();
        verify(emails).save(queued.capture());
        assertThat(queued.getValue().getOrderId()).isEqualTo(order.getId());
        assertThat(queued.getValue().getNextAttemptAt()).isEqualTo(NOW);
        assertThat(queued.getValue().getTraceparent())
                .contains(approval.context().traceId());
        verifyNoInteractions(client);
    }

    @Test
    void anOrderWithoutAConfirmedAddressGetsNone() {
        CustomerOrder order = pendingOrder(activeHold(CUSTOMER));
        ReflectionTestUtils.setField(order, "ticketEmail", null);

        service.queue(order, NOW);

        verifyNoInteractions(emails, client);
    }

    /** A slow mail server must hold no connection and no row lock; meanwhile the other instance leaves it alone. */
    @Test
    void sendsWhatIsDueWithNoTransactionOpen() {
        TicketEmail due = dueEmail();
        Email written = written(due);
        doAnswer(call -> {
                    assertThat(transactions.open).isFalse();
                    assertThat(due.getNextAttemptAt()).isEqualTo(NOW.plus(Duration.ofMinutes(5)));
                    return null;
                })
                .when(client)
                .send(any());
        when(emails.lockDue(NOW, 20)).thenReturn(List.of(due));

        service.sendDue();

        verify(client).send(written);
        assertThat(due.getStatus()).isEqualTo(TicketEmailStatus.SENT);
        assertThat(due.getSentAt()).isEqualTo(NOW);
    }

    @Test
    void sendingJoinsThePurchasesTrace() {
        TicketEmail due = dueEmail();
        written(due);
        ReflectionTestUtils.setField(due, "traceparent", "00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-01");
        List<String> traceIds = new ArrayList<>();
        doAnswer(call -> traceIds.add(tracer.currentTraceContext().context().traceId()))
                .when(client)
                .send(any());
        when(emails.lockDue(NOW, 20)).thenReturn(List.of(due));

        service.sendDue();

        assertThat(traceIds).containsExactly("0af7651916cd43dd8448eb211c80319c");
        assertThat(tracer.currentTraceContext().context()).isNull();
    }

    @Test
    void aServerThatIsDownGetsLongerPauses() {
        TicketEmail due = dueEmail();
        written(due);
        serverDown();
        when(emails.lockDue(NOW, 20)).thenReturn(List.of(due));

        service.sendDue();
        assertThat(due.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(30));
        service.sendDue();
        assertThat(due.getNextAttemptAt()).isEqualTo(NOW.plusSeconds(60));

        assertThat(due.getStatus()).isEqualTo(TicketEmailStatus.QUEUED);
        assertThat(due.getAttempts()).isEqualTo(2);
    }

    @Test
    void givesUpAfterTheLastAttempt() {
        TicketEmail due = dueEmail();
        written(due);
        serverDown();
        when(emails.lockDue(NOW, 20)).thenReturn(List.of(due));

        IntStream.range(0, 11).forEach(round -> service.sendDue());
        assertThat(due.getStatus()).isEqualTo(TicketEmailStatus.QUEUED);
        service.sendDue();

        assertThat(due.getStatus()).isEqualTo(TicketEmailStatus.GAVE_UP);
        assertThat(due.getAttempts()).isEqualTo(12);
    }

    @Test
    void oneThatCannotBeWrittenDoesNotHoldTheOthers() {
        TicketEmail broken = dueEmail();
        TicketEmail fine = dueEmail();
        when(orders.findById(broken.getOrderId())).thenReturn(Optional.empty());
        written(fine);
        when(emails.lockDue(NOW, 20)).thenReturn(List.of(broken, fine));

        service.sendDue();

        assertThat(broken.getStatus()).isEqualTo(TicketEmailStatus.QUEUED);
        assertThat(broken.getAttempts()).isEqualTo(1);
        assertThat(fine.getStatus()).isEqualTo(TicketEmailStatus.SENT);
    }

    /** A server slow enough to outlive the claim: what is left may already be with the other instance. */
    @Test
    void sendsNothingElseOnceTheClaimRunsOut() {
        TicketEmail first = dueEmail();
        TicketEmail second = dueEmail();
        Email written = written(first);
        written(second);
        doAnswer(call -> {
                    clock.advance(Duration.ofMinutes(5));
                    return null;
                })
                .when(client)
                .send(any());
        when(emails.lockDue(NOW, 20)).thenReturn(List.of(first, second));

        service.sendDue();

        verify(client).send(written);
        verifyNoMoreInteractions(client);
        assertThat(first.getStatus()).isEqualTo(TicketEmailStatus.SENT);
        assertThat(second.getStatus()).isEqualTo(TicketEmailStatus.QUEUED);
        assertThat(second.getAttempts()).isZero();
    }

    private TicketEmail dueEmail() {
        TicketEmail email = TicketEmail.queue(UUID.randomUUID(), null, NOW);
        when(emails.findById(email.getOrderId())).thenReturn(Optional.of(email));
        return email;
    }

    /** The order behind the e-mail, its tickets, and what the writer makes of them. */
    private Email written(TicketEmail email) {
        CustomerOrder order = pendingOrder(activeHold(CUSTOMER));
        ReflectionTestUtils.setField(order, "id", email.getOrderId());
        List<Ticket> issued = List.of(ticket(UUID.randomUUID(), order, 0, "code"));
        Email written = new Email(
                email.getOrderId().toString(), "cliente@example.com", "Seu ingresso", "texto", "<p>", List.of());
        when(orders.findById(email.getOrderId())).thenReturn(Optional.of(order));
        when(tickets.findByOrderIdOrderByRowLabelAscNumberAsc(email.getOrderId()))
                .thenReturn(issued);
        when(writer.write(order, sale, issued)).thenReturn(written);
        return written;
    }

    private void serverDown() {
        doThrow(new EmailDeliveryException("The mail server did not take it: ConnectException", null))
                .when(client)
                .send(any());
    }

    /** Runs the work at once and knows whether a transaction is open. */
    private static final class WatchedTransactions implements TransactionOperations {

        private boolean open;

        @Override
        public <T> T execute(TransactionCallback<T> work) {
            open = true;
            try {
                return work.doInTransaction(new SimpleTransactionStatus());
            } finally {
                open = false;
            }
        }
    }
}
