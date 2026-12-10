package br.dev.erick.soldout.fixture.bad.service;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

@Service
public class FieldInjectedService {

    @Autowired
    private TicketManager ticketManager;

    public int count() {
        return ticketManager.count();
    }
}
