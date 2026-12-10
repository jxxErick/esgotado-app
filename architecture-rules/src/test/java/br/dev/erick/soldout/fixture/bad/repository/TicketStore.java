package br.dev.erick.soldout.fixture.bad.repository;

import java.util.HashMap;
import java.util.Map;

public class TicketStore {

    private final Map<Long, String> tickets = new HashMap<>();

    public String find(long id) {
        return tickets.get(id);
    }
}
