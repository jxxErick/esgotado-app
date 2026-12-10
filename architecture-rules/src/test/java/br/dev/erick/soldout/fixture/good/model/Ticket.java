package br.dev.erick.soldout.fixture.good.model;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import java.math.BigDecimal;

@Entity
public class Ticket {

    @Id
    private Long id;

    private BigDecimal price;

    protected Ticket() {}

    public Long getId() {
        return id;
    }

    public BigDecimal getPrice() {
        return price;
    }
}
