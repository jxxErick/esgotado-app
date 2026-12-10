package br.dev.erick.soldout.fixture.good.controller;

import br.dev.erick.soldout.fixture.good.dto.TicketResponse;
import br.dev.erick.soldout.fixture.good.service.TicketService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class TicketController {

    private final TicketService ticketService;

    public TicketController(TicketService ticketService) {
        this.ticketService = ticketService;
    }

    @GetMapping("/tickets/{id}")
    public TicketResponse find(@PathVariable long id) {
        return ticketService.find(id);
    }
}
