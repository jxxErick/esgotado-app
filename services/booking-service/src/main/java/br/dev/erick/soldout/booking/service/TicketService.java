package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.TicketResponse;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.model.TicketClaims;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.TicketRepository;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** One ticket per seat of a confirmed order, each with its signed QR code (RF15, RF21). */
@Service
public class TicketService {

    private final TicketRepository tickets;
    private final EventSaleRepository sales;
    private final TicketSigner signer;

    public TicketService(TicketRepository tickets, EventSaleRepository sales, TicketSigner signer) {
        this.tickets = tickets;
        this.sales = sales;
        this.signer = signer;
    }

    /** Runs in the confirmation's transaction: no confirmed order without its tickets, and no ticket without it. */
    @Transactional(propagation = Propagation.MANDATORY)
    public List<Ticket> issue(CustomerOrder order, Instant now) {
        List<Ticket> issued = order.getItems().stream()
                .map(item -> {
                    UUID ticketId = UUID.randomUUID();
                    String code = signer.sign(new TicketClaims(ticketId, order.getEventId()));
                    return Ticket.issue(ticketId, order, item, code, now);
                })
                .toList();
        return tickets.saveAll(issued);
    }

    /** "Meus ingressos", newest purchase first. */
    @Transactional(readOnly = true)
    public List<TicketResponse> list(UUID customerId) {
        List<Ticket> owned = tickets.findByCustomerIdOrderByIssuedAtDescRowLabelAscNumberAsc(customerId);
        Map<UUID, EventSale> salesById =
                sales
                        .findAllById(owned.stream()
                                .map(Ticket::getEventId)
                                .distinct()
                                .toList())
                        .stream()
                        .collect(Collectors.toMap(EventSale::getId, Function.identity()));
        return owned.stream()
                .map(ticket -> TicketResponse.of(ticket, salesById.get(ticket.getEventId())))
                .toList();
    }
}
