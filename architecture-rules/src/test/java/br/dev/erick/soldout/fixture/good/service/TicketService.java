package br.dev.erick.soldout.fixture.good.service;

import br.dev.erick.soldout.fixture.good.client.PspClient;
import br.dev.erick.soldout.fixture.good.dto.TicketResponse;
import br.dev.erick.soldout.fixture.good.exception.TicketNotFoundException;
import br.dev.erick.soldout.fixture.good.model.Ticket;
import br.dev.erick.soldout.fixture.good.repository.TicketRepository;
import br.dev.erick.soldout.fixture.good.service.pricing.PriceRule;
import java.math.BigDecimal;
import java.util.List;
import org.springframework.stereotype.Service;

@Service
public class TicketService {

    private final TicketRepository ticketRepository;
    private final PspClient pspClient;
    private final List<PriceRule> priceRules;

    public TicketService(TicketRepository ticketRepository, PspClient pspClient, List<PriceRule> priceRules) {
        this.ticketRepository = ticketRepository;
        this.pspClient = pspClient;
        this.priceRules = priceRules;
    }

    public TicketResponse find(long id) {
        Ticket ticket = ticketRepository.findById(id).orElseThrow(() -> new TicketNotFoundException(id));
        BigDecimal price = ticket.getPrice();
        for (PriceRule rule : priceRules) {
            price = rule.apply(price);
        }
        return new TicketResponse(ticket.getId(), price, pspClient.status(ticket.getId()));
    }
}
