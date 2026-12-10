package br.dev.erick.soldout.catalog.service;

import br.dev.erick.soldout.catalog.dto.CreateEventRequest;
import br.dev.erick.soldout.catalog.dto.EventPublishedMessage;
import br.dev.erick.soldout.catalog.dto.EventPublishedMessage.PublishedSeat;
import br.dev.erick.soldout.catalog.dto.EventPublishedMessage.PublishedSector;
import br.dev.erick.soldout.catalog.dto.OrganizerEventResponse;
import br.dev.erick.soldout.catalog.dto.SetPricesRequest;
import br.dev.erick.soldout.catalog.exception.ForbiddenException;
import br.dev.erick.soldout.catalog.exception.NotFoundException;
import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.Venue;
import br.dev.erick.soldout.catalog.model.WaitingRoom;
import br.dev.erick.soldout.catalog.repository.EventRepository;
import br.dev.erick.soldout.catalog.repository.SeatRepository;
import java.time.Clock;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The organizer's side of an event: draft, prices and publication (RF02–RF04, RF06). */
@Service
public class EventService {

    private final EventRepository eventRepository;
    private final SeatRepository seatRepository;
    private final VenueService venueService;
    private final MessagePublisher messagePublisher;
    private final Clock clock;

    public EventService(
            EventRepository eventRepository,
            SeatRepository seatRepository,
            VenueService venueService,
            MessagePublisher messagePublisher,
            Clock clock) {
        this.eventRepository = eventRepository;
        this.seatRepository = seatRepository;
        this.venueService = venueService;
        this.messagePublisher = messagePublisher;
        this.clock = clock;
    }

    @Transactional
    public OrganizerEventResponse createDraft(UUID organizerId, CreateEventRequest request) {
        Venue venue = venueService.requireOwned(organizerId, request.venueId());
        Event event = Event.draft(organizerId, venue, request.toDetails(), clock.instant());
        return OrganizerEventResponse.from(eventRepository.save(event));
    }

    @Transactional(readOnly = true)
    public List<OrganizerEventResponse> listMine(UUID organizerId) {
        return eventRepository.findByOrganizerIdOrderByStartsAt(organizerId).stream()
                .map(OrganizerEventResponse::from)
                .toList();
    }

    @Transactional
    public OrganizerEventResponse replacePrices(UUID organizerId, UUID eventId, SetPricesRequest request) {
        Event event = requireOwned(organizerId, eventId);
        event.replacePrices(request.toPriceBySector());
        return OrganizerEventResponse.from(event);
    }

    /** Opens the sales and, in the same transaction, queues EventPublished with every seat and its price. */
    @Transactional
    public OrganizerEventResponse publish(UUID organizerId, UUID eventId) {
        Event event = requireOwned(organizerId, eventId);
        event.publish(clock.instant());
        messagePublisher.publish(EventPublishedMessage.TOPIC, event.getId().toString(), toPublishedMessage(event));
        return OrganizerEventResponse.from(event);
    }

    private Event requireOwned(UUID organizerId, UUID eventId) {
        Event event =
                eventRepository.findById(eventId).orElseThrow(() -> new NotFoundException("Evento não encontrado."));
        if (!event.isOwnedBy(organizerId)) {
            throw new ForbiddenException("Esse evento é de outro organizador.");
        }
        return event;
    }

    private EventPublishedMessage toPublishedMessage(Event event) {
        Venue venue = event.getVenue();
        Map<UUID, List<PublishedSeat>> seatsBySector = seatRepository.findAllOfVenueInMapOrder(venue.getId()).stream()
                .collect(Collectors.groupingBy(
                        seat -> seat.getSector().getId(),
                        LinkedHashMap::new,
                        Collectors.mapping(
                                seat -> new PublishedSeat(seat.getId(), seat.getRowLabel(), seat.getNumber()),
                                Collectors.toList())));
        List<PublishedSector> sectors = venue.getSectors().stream()
                .map(sector -> new PublishedSector(
                        sector.getId(),
                        sector.getName(),
                        event.priceOf(sector).orElseThrow(),
                        seatsBySector.getOrDefault(sector.getId(), List.of())))
                .toList();
        WaitingRoom room = event.getWaitingRoom();
        return new EventPublishedMessage(
                event.getId(),
                event.getOrganizerId(),
                event.getTitle(),
                event.getCategory().name(),
                venue.getName(),
                venue.getCity(),
                event.getStartsAt(),
                event.getMaxSeatsPerOrder(),
                new EventPublishedMessage.WaitingRoom(room.enabled(), room.batchSize(), room.intervalSeconds()),
                sectors);
    }
}
