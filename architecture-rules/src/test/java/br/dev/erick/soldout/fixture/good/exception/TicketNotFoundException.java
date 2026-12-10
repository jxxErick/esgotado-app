package br.dev.erick.soldout.fixture.good.exception;

public class TicketNotFoundException extends RuntimeException {

    public TicketNotFoundException(long id) {
        super("Ticket " + id + " not found");
    }
}
