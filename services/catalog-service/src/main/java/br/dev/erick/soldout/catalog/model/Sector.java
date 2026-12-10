package br.dev.erick.soldout.catalog.model;

import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.ManyToOne;
import java.util.UUID;

/** A block of the venue with the same price: rows A, B, C… with seats 1…n in each. */
@Entity
public class Sector {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    private Venue venue;

    private String name;
    private int rowCount;
    private int seatsPerRow;
    private int position;

    protected Sector() {}

    Sector(Venue venue, String name, int rowCount, int seatsPerRow, int position) {
        this.venue = venue;
        this.name = name;
        this.rowCount = rowCount;
        this.seatsPerRow = seatsPerRow;
        this.position = position;
    }

    public int seatCount() {
        return rowCount * seatsPerRow;
    }

    public UUID getId() {
        return id;
    }

    public Venue getVenue() {
        return venue;
    }

    public String getName() {
        return name;
    }

    public int getRowCount() {
        return rowCount;
    }

    public int getSeatsPerRow() {
        return seatsPerRow;
    }

    public int getPosition() {
        return position;
    }
}
