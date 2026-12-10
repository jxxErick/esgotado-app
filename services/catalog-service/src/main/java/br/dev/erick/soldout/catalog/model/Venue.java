package br.dev.erick.soldout.catalog.model;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** A place with numbered seats, owned by the organizer who registered it (RF01, RF06). */
@Entity
public class Venue {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    private UUID organizerId;
    private String name;
    private String city;
    private String address;
    private Instant createdAt;

    @OneToMany(mappedBy = "venue", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("position")
    private List<Sector> sectors = new ArrayList<>();

    protected Venue() {}

    public Venue(UUID organizerId, String name, String city, String address, Instant createdAt) {
        this.organizerId = organizerId;
        this.name = name;
        this.city = city;
        this.address = address;
        this.createdAt = createdAt;
    }

    public Sector addSector(String sectorName, int rowCount, int seatsPerRow) {
        Sector sector = new Sector(this, sectorName, rowCount, seatsPerRow, sectors.size() + 1);
        sectors.add(sector);
        return sector;
    }

    public boolean isOwnedBy(UUID userId) {
        return organizerId.equals(userId);
    }

    public int seatCount() {
        return sectors.stream().mapToInt(Sector::seatCount).sum();
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrganizerId() {
        return organizerId;
    }

    public String getName() {
        return name;
    }

    public String getCity() {
        return city;
    }

    public String getAddress() {
        return address;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public List<Sector> getSectors() {
        return List.copyOf(sectors);
    }
}
