package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.CheckInEventResponse;
import br.dev.erick.soldout.booking.dto.CheckInRequest;
import br.dev.erick.soldout.booking.dto.CheckInResponse;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.model.TicketClaims;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.TicketRepository;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The gate (RF22, RF23): the signature says whether the QR is ours, and one conditional UPDATE says whether this read
 * is the first. Two gates reading the same ticket at once get one VALID and one ALREADY_USED, because the database
 * makes the second UPDATE wait for the first and then finds nothing left to change (docs/02-design.md §7.4).
 */
@Service
public class CheckInService {

    static final String NOT_OURS = "Este QR não é um ingresso do Esgotado: pode ser falso ou ter sido alterado.";
    static final String ANOTHER_EVENT = "Este ingresso é de outro evento.";
    static final String UNKNOWN_TICKET = "Não encontramos este ingresso nas vendas.";

    /** A show stays on the gate's list until this long after it starts, for whoever arrives late. */
    private static final Duration LATE_ARRIVALS = Duration.ofHours(12);

    private final TicketRepository tickets;
    private final EventSaleRepository sales;
    private final TicketVerifier verifier;
    private final BookingMetrics metrics;
    private final Clock clock;

    public CheckInService(
            TicketRepository tickets,
            EventSaleRepository sales,
            TicketVerifier verifier,
            BookingMetrics metrics,
            Clock clock) {
        this.tickets = tickets;
        this.sales = sales;
        this.verifier = verifier;
        this.metrics = metrics;
        this.clock = clock;
    }

    @Transactional
    public CheckInResponse checkIn(CheckInRequest request) {
        CheckInResponse answer = answer(request);
        metrics.checkedIn(answer.result());
        return answer;
    }

    private CheckInResponse answer(CheckInRequest request) {
        EventSale sale = sales.findById(request.eventId())
                .orElseThrow(() -> new NotFoundException(EventSaleService.SALE_NOT_FOUND));
        Optional<TicketClaims> claims = verifier.verify(request.code().strip());
        if (claims.isEmpty()) {
            return CheckInResponse.invalid(NOT_OURS);
        }
        UUID ticketId = claims.get().ticketId();
        if (!claims.get().eventId().equals(sale.getId())) {
            return sales.findById(claims.get().eventId())
                    .map(other -> CheckInResponse.ofAnotherEvent(ticketId, other, ANOTHER_EVENT))
                    .orElseGet(() -> CheckInResponse.invalid(ANOTHER_EVENT));
        }
        Optional<Ticket> ticket = tickets.findById(ticketId);
        if (ticket.isEmpty()) {
            return CheckInResponse.invalid(UNKNOWN_TICKET);
        }
        // As Postgres keeps it, so this answer and a later ALREADY_USED show the same instant
        Instant now = clock.instant().truncatedTo(ChronoUnit.MICROS);
        String gate = request.gate().strip();
        if (tickets.checkIn(ticketId, now, gate) == 1) {
            return CheckInResponse.valid(ticket.get(), sale, now, gate);
        }
        // Another read won; the UPDATE cleared what this transaction had loaded, so this reads what the winner wrote
        return tickets.findById(ticketId)
                .map(used -> CheckInResponse.alreadyUsed(used, sale))
                .orElseGet(() -> CheckInResponse.invalid(UNKNOWN_TICKET));
    }

    /** The shows a gate can work: the one that started a few hours ago and the next ones, soonest first. */
    @Transactional(readOnly = true)
    public List<CheckInEventResponse> events() {
        return sales.findTop50ByStartsAtAfterOrderByStartsAtAsc(clock.instant().minus(LATE_ARRIVALS)).stream()
                .map(CheckInEventResponse::of)
                .toList();
    }
}
