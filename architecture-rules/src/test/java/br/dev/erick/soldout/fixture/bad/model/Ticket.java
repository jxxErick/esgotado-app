package br.dev.erick.soldout.fixture.bad.model;

import br.dev.erick.soldout.fixture.bad.dto.TicketDto;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;

/** Knows about a DTO: the model should not depend on any other layer. */
@Entity
public class Ticket {

    @Id
    private Long id;

    protected Ticket() {}

    public TicketDto toDto() {
        TicketDto dto = new TicketDto();
        dto.setId(id);
        return dto;
    }
}
