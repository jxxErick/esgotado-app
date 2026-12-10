package br.dev.erick.soldout.catalog.model;

import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.ManyToOne;
import java.util.UUID;

/** One numbered seat. Generated with the venue and never changed afterwards. */
@Entity
public class Seat {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    private Sector sector;

    private String rowLabel;
    private int number;

    protected Seat() {}

    public Seat(Sector sector, String rowLabel, int number) {
        this.sector = sector;
        this.rowLabel = rowLabel;
        this.number = number;
    }

    public UUID getId() {
        return id;
    }

    public Sector getSector() {
        return sector;
    }

    public String getRowLabel() {
        return rowLabel;
    }

    public int getNumber() {
        return number;
    }
}
