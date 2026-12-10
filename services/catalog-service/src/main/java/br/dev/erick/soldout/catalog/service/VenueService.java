package br.dev.erick.soldout.catalog.service;

import br.dev.erick.soldout.catalog.config.CatalogProperties;
import br.dev.erick.soldout.catalog.dto.CreateVenueRequest;
import br.dev.erick.soldout.catalog.dto.SectorRequest;
import br.dev.erick.soldout.catalog.dto.VenueResponse;
import br.dev.erick.soldout.catalog.exception.BusinessRuleException;
import br.dev.erick.soldout.catalog.exception.ForbiddenException;
import br.dev.erick.soldout.catalog.exception.NotFoundException;
import br.dev.erick.soldout.catalog.model.Venue;
import br.dev.erick.soldout.catalog.repository.SeatRepository;
import br.dev.erick.soldout.catalog.repository.VenueRepository;
import java.time.Clock;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Venues of an organizer, with their seats generated once at registration (RF01, RF06). */
@Service
public class VenueService {

    /** Numbers in messages read the Brazilian way: 5.000 */
    private static final Locale BRAZIL = Locale.forLanguageTag("pt-BR");

    private final VenueRepository venueRepository;
    private final SeatRepository seatRepository;
    private final SeatLayoutService seatLayoutService;
    private final CatalogProperties properties;
    private final Clock clock;

    public VenueService(
            VenueRepository venueRepository,
            SeatRepository seatRepository,
            SeatLayoutService seatLayoutService,
            CatalogProperties properties,
            Clock clock) {
        this.venueRepository = venueRepository;
        this.seatRepository = seatRepository;
        this.seatLayoutService = seatLayoutService;
        this.properties = properties;
        this.clock = clock;
    }

    @Transactional
    public VenueResponse create(UUID organizerId, CreateVenueRequest request) {
        requireDistinctSectorNames(request.sectors());
        requireSeatLimit(request.sectors());
        Venue venue = new Venue(
                organizerId,
                request.name().strip(),
                request.city().strip(),
                request.address().strip(),
                clock.instant());
        request.sectors()
                .forEach(sector -> venue.addSector(sector.name().strip(), sector.rowCount(), sector.seatsPerRow()));
        venueRepository.save(venue);
        venue.getSectors().forEach(sector -> seatRepository.saveAll(seatLayoutService.layOut(sector)));
        return VenueResponse.from(venue);
    }

    @Transactional(readOnly = true)
    public List<VenueResponse> listMine(UUID organizerId) {
        return venueRepository.findByOrganizerIdOrderByName(organizerId).stream()
                .map(VenueResponse::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public VenueResponse find(UUID organizerId, UUID venueId) {
        return VenueResponse.from(requireOwned(organizerId, venueId));
    }

    Venue requireOwned(UUID organizerId, UUID venueId) {
        Venue venue =
                venueRepository.findById(venueId).orElseThrow(() -> new NotFoundException("Local não encontrado."));
        if (!venue.isOwnedBy(organizerId)) {
            throw new ForbiddenException("Esse local é de outro organizador.");
        }
        return venue;
    }

    private void requireDistinctSectorNames(List<SectorRequest> sectors) {
        Set<String> names = new HashSet<>();
        for (SectorRequest sector : sectors) {
            if (!names.add(sector.name().strip().toLowerCase(Locale.ROOT))) {
                throw new BusinessRuleException("Dois setores não podem ter o mesmo nome: "
                        + sector.name().strip() + ".");
            }
        }
    }

    private void requireSeatLimit(List<SectorRequest> sectors) {
        int seats = sectors.stream()
                .mapToInt(sector -> sector.rowCount() * sector.seatsPerRow())
                .sum();
        if (seats > properties.maxSeatsPerVenue()) {
            throw new BusinessRuleException(String.format(
                    BRAZIL,
                    "Um local pode ter no máximo %,d assentos; este teria %,d.",
                    properties.maxSeatsPerVenue(),
                    seats));
        }
    }
}
