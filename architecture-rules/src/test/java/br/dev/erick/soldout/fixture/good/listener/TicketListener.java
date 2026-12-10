package br.dev.erick.soldout.fixture.good.listener;

import br.dev.erick.soldout.fixture.good.service.TicketService;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;

@Component
public class TicketListener {

    private final TicketService ticketService;

    public TicketListener(TicketService ticketService) {
        this.ticketService = ticketService;
    }

    @KafkaListener(topics = "ticket.events")
    public void onTicketRequested(String ticketId) {
        ticketService.find(Long.parseLong(ticketId));
    }
}
