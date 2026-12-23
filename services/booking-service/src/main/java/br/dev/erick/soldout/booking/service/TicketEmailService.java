package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.client.EmailClient;
import br.dev.erick.soldout.booking.config.TicketEmailProperties;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Email;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.TicketEmail;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.TicketEmailRepository;
import br.dev.erick.soldout.booking.repository.TicketRepository;
import io.micrometer.tracing.CurrentTraceContext;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionOperations;

/**
 * E-mails the tickets of a paid order (RF31). The confirmation only puts the e-mail in line; a job sends it, never
 * inside a database transaction, so a mail server that is slow or down holds no sale (docs/02-design.md §7.7). What
 * the server did not take is tried again with longer and longer pauses.
 */
@Service
public class TicketEmailService {

    private static final Logger log = LoggerFactory.getLogger(TicketEmailService.class);

    private final TicketEmailRepository emails;
    private final CustomerOrderRepository orders;
    private final EventSaleRepository sales;
    private final TicketRepository tickets;
    private final TicketEmailWriter writer;
    private final EmailClient client;
    private final RetryBackoff backoff;
    private final TransactionOperations transactions;
    private final TraceHandoff traces;
    private final TicketEmailProperties properties;
    private final Clock clock;

    public TicketEmailService(
            TicketEmailRepository emails,
            CustomerOrderRepository orders,
            EventSaleRepository sales,
            TicketRepository tickets,
            TicketEmailWriter writer,
            EmailClient client,
            RetryBackoff backoff,
            TransactionOperations transactions,
            TraceHandoff traces,
            TicketEmailProperties properties,
            Clock clock) {
        this.emails = emails;
        this.orders = orders;
        this.sales = sales;
        this.tickets = tickets;
        this.writer = writer;
        this.client = client;
        this.backoff = backoff;
        this.transactions = transactions;
        this.traces = traces;
        this.properties = properties;
        this.clock = clock;
    }

    /** Runs in the confirmation's transaction: only an order that was really confirmed has an e-mail to send. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void queue(CustomerOrder order, Instant now) {
        if (order.getTicketEmail() == null) {
            return;
        }
        emails.save(TicketEmail.queue(order.getId(), traces.current(), now));
    }

    /** Sends what is due; each instance takes a different batch (SKIP LOCKED). */
    @Scheduled(fixedDelayString = "${soldout.ticket-email.send-interval}")
    public void sendDue() {
        for (TicketEmail email : transactions.execute(status -> claimDue(clock.instant()))) {
            // The mail server was slow enough to outlive the claim: the other instance may already have what is left
            if (!clock.instant().isBefore(email.getNextAttemptAt())) {
                return;
            }
            send(email);
        }
    }

    private List<TicketEmail> claimDue(Instant now) {
        List<TicketEmail> due = emails.lockDue(now, properties.batchSize());
        due.forEach(email -> email.claimUntil(now.plus(properties.claimDuration())));
        return due;
    }

    private void send(TicketEmail claimed) {
        UUID orderId = claimed.getOrderId();
        try (CurrentTraceContext.Scope scope = traces.resume(claimed.getTraceparent())) {
            try {
                client.send(transactions.execute(status -> write(orderId)));
            } catch (RuntimeException failure) {
                // Whatever went wrong with this one, the others of the round still go
                transactions.executeWithoutResult(status -> recordFailure(orderId, failure));
                return;
            }
            transactions.executeWithoutResult(
                    status -> emails.findById(orderId).orElseThrow().markSent(clock.instant()));
            log.info("Tickets of order {} e-mailed", orderId);
        }
    }

    private Email write(UUID orderId) {
        CustomerOrder order = orders.findById(orderId).orElseThrow();
        EventSale sale = sales.findById(order.getEventId()).orElseThrow();
        return writer.write(order, sale, tickets.findByOrderIdOrderByRowLabelAscNumberAsc(orderId));
    }

    private void recordFailure(UUID orderId, RuntimeException failure) {
        TicketEmail email = emails.findById(orderId).orElseThrow();
        int failures = email.getAttempts() + 1;
        if (failures >= properties.maxAttempts()) {
            email.giveUp();
            log.warn(
                    "Gave up e-mailing the tickets of order {} after {} attempts: {}",
                    orderId,
                    failures,
                    failure.toString());
            return;
        }
        email.sendFailed(backoff.nextAttemptAt(failures, clock.instant()));
        log.warn(
                "Tickets of order {} not e-mailed after {} attempt(s), next try at {}: {}",
                orderId,
                failures,
                email.getNextAttemptAt(),
                failure.toString());
    }
}
