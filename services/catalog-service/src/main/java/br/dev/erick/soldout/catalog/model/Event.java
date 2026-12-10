package br.dev.erick.soldout.catalog.model;

import br.dev.erick.soldout.catalog.exception.BusinessRuleException;
import br.dev.erick.soldout.catalog.exception.ConflictException;
import jakarta.persistence.CollectionTable;
import jakarta.persistence.Column;
import jakarta.persistence.ElementCollection;
import jakarta.persistence.Embedded;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.MapKeyColumn;
import jakarta.persistence.Version;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/** A show at a venue. Prepared as a draft, priced per sector, then published, which opens the sales (RF02–RF04). */
@Entity
public class Event {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    private UUID organizerId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    private Venue venue;

    private String title;
    private String description;

    @Enumerated(EnumType.STRING)
    private EventCategory category;

    private Instant startsAt;

    @Enumerated(EnumType.STRING)
    private EventStatus status;

    private int maxSeatsPerOrder;

    @Embedded
    private WaitingRoom waitingRoom;

    private Instant createdAt;
    private Instant publishedAt;

    @Version
    private long version;

    @ElementCollection
    @CollectionTable(name = "event_price", joinColumns = @JoinColumn(name = "event_id"))
    @MapKeyColumn(name = "sector_id")
    @Column(name = "price")
    private Map<UUID, BigDecimal> prices = new HashMap<>();

    protected Event() {}

    private Event(UUID organizerId, Venue venue, EventDetails details, Instant createdAt) {
        this.organizerId = organizerId;
        this.venue = venue;
        this.title = details.title();
        this.description = details.description();
        this.category = details.category();
        this.startsAt = details.startsAt();
        this.maxSeatsPerOrder = details.maxSeatsPerOrder();
        this.waitingRoom = details.waitingRoom();
        this.status = EventStatus.DRAFT;
        this.createdAt = createdAt;
    }

    public static Event draft(UUID organizerId, Venue venue, EventDetails details, Instant now) {
        if (!details.startsAt().isAfter(now)) {
            throw new BusinessRuleException("A data do evento precisa ser no futuro.");
        }
        return new Event(organizerId, venue, details, now);
    }

    /** Replaces every price; only while the event is a draft, since sales use the published prices. */
    public void replacePrices(Map<UUID, BigDecimal> newPrices) {
        requireDraft("Os preços não mudam depois que as vendas abrem.");
        Set<UUID> venueSectors = sectorIds();
        if (!venueSectors.containsAll(newPrices.keySet())) {
            throw new BusinessRuleException("Algum setor informado não é deste local.");
        }
        prices.clear();
        prices.putAll(newPrices);
    }

    /** Opens the sales: every sector needs a price and the event must still be ahead (RF03, RF04). */
    public void publish(Instant now) {
        requireDraft("O evento já foi publicado.");
        if (!prices.keySet().containsAll(sectorIds())) {
            throw new BusinessRuleException("Defina o preço de todos os setores antes de publicar.");
        }
        if (!startsAt.isAfter(now)) {
            throw new BusinessRuleException("A data do evento já passou.");
        }
        status = EventStatus.PUBLISHED;
        publishedAt = now;
    }

    public boolean isOwnedBy(UUID userId) {
        return organizerId.equals(userId);
    }

    public boolean isPublished() {
        return status == EventStatus.PUBLISHED;
    }

    public Optional<BigDecimal> priceOf(Sector sector) {
        return Optional.ofNullable(prices.get(sector.getId()));
    }

    public Optional<BigDecimal> lowestPrice() {
        return prices.values().stream().min(BigDecimal::compareTo);
    }

    private void requireDraft(String detail) {
        if (status != EventStatus.DRAFT) {
            throw new ConflictException(detail);
        }
    }

    private Set<UUID> sectorIds() {
        return venue.getSectors().stream().map(Sector::getId).collect(Collectors.toUnmodifiableSet());
    }

    public UUID getId() {
        return id;
    }

    public UUID getOrganizerId() {
        return organizerId;
    }

    public Venue getVenue() {
        return venue;
    }

    public String getTitle() {
        return title;
    }

    public String getDescription() {
        return description;
    }

    public EventCategory getCategory() {
        return category;
    }

    public Instant getStartsAt() {
        return startsAt;
    }

    public EventStatus getStatus() {
        return status;
    }

    public int getMaxSeatsPerOrder() {
        return maxSeatsPerOrder;
    }

    public WaitingRoom getWaitingRoom() {
        return waitingRoom;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getPublishedAt() {
        return publishedAt;
    }
}
