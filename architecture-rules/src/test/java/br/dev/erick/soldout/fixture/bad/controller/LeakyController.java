package br.dev.erick.soldout.fixture.bad.controller;

import br.dev.erick.soldout.fixture.bad.model.Ticket;
import br.dev.erick.soldout.fixture.bad.repository.TicketRepository;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

/** Skips the service and hands the entity straight to the client. */
@RestController
public class LeakyController {

    private final TicketRepository ticketRepository;

    public LeakyController(TicketRepository ticketRepository) {
        this.ticketRepository = ticketRepository;
    }

    @GetMapping("/tickets/{id}")
    public Ticket find(@PathVariable long id) {
        return ticketRepository.findById(id).orElseThrow();
    }
}
