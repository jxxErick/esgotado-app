package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.OTHER_ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.camarote;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.draft;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.pista;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.prices;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.seat;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.venue;
import static java.time.temporal.ChronoUnit.DAYS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.tuple;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.catalog.dto.CreateEventRequest;
import br.dev.erick.soldout.catalog.dto.EventPublishedMessage;
import br.dev.erick.soldout.catalog.dto.EventPublishedMessage.PublishedSeat;
import br.dev.erick.soldout.catalog.dto.EventPublishedMessage.PublishedSector;
import br.dev.erick.soldout.catalog.dto.OrganizerEventResponse;
import br.dev.erick.soldout.catalog.dto.SectorPriceRequest;
import br.dev.erick.soldout.catalog.dto.SectorPriceResponse;
import br.dev.erick.soldout.catalog.dto.SetPricesRequest;
import br.dev.erick.soldout.catalog.dto.WaitingRoomSettings;
import br.dev.erick.soldout.catalog.exception.BusinessRuleException;
import br.dev.erick.soldout.catalog.exception.ForbiddenException;
import br.dev.erick.soldout.catalog.exception.NotFoundException;
import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.model.EventStatus;
import br.dev.erick.soldout.catalog.model.Seat;
import br.dev.erick.soldout.catalog.model.Venue;
import br.dev.erick.soldout.catalog.repository.EventRepository;
import br.dev.erick.soldout.catalog.repository.SeatRepository;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Captor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class EventServiceTest {

    @Mock
    private EventRepository eventRepository;

    @Mock
    private SeatRepository seatRepository;

    @Mock
    private VenueService venueService;

    @Mock
    private MessagePublisher messagePublisher;

    @Captor
    private ArgumentCaptor<EventPublishedMessage> publishedMessage;

    private final Venue venue = venue();
    private EventService eventService;

    @BeforeEach
    void setUp() {
        eventService = new EventService(eventRepository, seatRepository, venueService, messagePublisher, CLOCK);
    }

    @Test
    void createsADraftAtTheOrganizersOwnVenue() {
        when(venueService.requireOwned(ORGANIZER, venue.getId())).thenReturn(venue);
        when(eventRepository.save(any(Event.class))).thenAnswer(call -> call.getArgument(0));

        OrganizerEventResponse event = eventService.createDraft(ORGANIZER, newEvent(null));

        assertThat(event.status()).isEqualTo(EventStatus.DRAFT);
        assertThat(event.title()).isEqualTo("Noite do Rock");
        assertThat(event.description()).isNull();
        assertThat(event.waitingRoom().enabled()).isFalse();
        assertThat(event.prices()).extracting(SectorPriceResponse::price).containsOnlyNulls();
    }

    @Test
    void keepsTheWaitingRoomTheOrganizerAskedFor() {
        when(venueService.requireOwned(ORGANIZER, venue.getId())).thenReturn(venue);
        when(eventRepository.save(any(Event.class))).thenAnswer(call -> call.getArgument(0));

        OrganizerEventResponse event =
                eventService.createDraft(ORGANIZER, newEvent(new WaitingRoomSettings(true, 100, 5)));

        assertThat(event.waitingRoom()).isEqualTo(new WaitingRoomSettings(true, 100, 5));
    }

    @Test
    void cannotCreateADraftAtAnotherOrganizersVenue() {
        when(venueService.requireOwned(OTHER_ORGANIZER, venue.getId()))
                .thenThrow(new ForbiddenException("Esse local é de outro organizador."));

        assertThatThrownBy(() -> eventService.createDraft(OTHER_ORGANIZER, newEvent(null)))
                .isInstanceOf(ForbiddenException.class);
        verifyNoInteractions(eventRepository);
    }

    @Test
    void setsThePriceOfEachSector() {
        Event event = draft(venue);
        when(eventRepository.findById(event.getId())).thenReturn(Optional.of(event));
        SetPricesRequest request = new SetPricesRequest(List.of(
                new SectorPriceRequest(pista(venue).getId(), new BigDecimal("150.00")),
                new SectorPriceRequest(camarote(venue).getId(), new BigDecimal("400.00"))));

        OrganizerEventResponse response = eventService.replacePrices(ORGANIZER, event.getId(), request);

        assertThat(response.prices())
                .extracting(SectorPriceResponse::sectorName, SectorPriceResponse::price)
                .containsExactly(tuple("Pista", new BigDecimal("150.00")), tuple("Camarote", new BigDecimal("400.00")));
    }

    @Test
    void publishingQueuesTheSeatMapWithItsPrices() {
        Event event = draft(venue);
        event.replacePrices(prices(venue));
        when(eventRepository.findById(event.getId())).thenReturn(Optional.of(event));
        Seat pistaA1 = seat(pista(venue), "A", 1);
        Seat pistaA2 = seat(pista(venue), "A", 2);
        Seat camaroteA1 = seat(camarote(venue), "A", 1);
        when(seatRepository.findAllOfVenueInMapOrder(venue.getId())).thenReturn(List.of(pistaA1, pistaA2, camaroteA1));

        OrganizerEventResponse response = eventService.publish(ORGANIZER, event.getId());

        assertThat(response.status()).isEqualTo(EventStatus.PUBLISHED);
        assertThat(response.publishedAt()).isEqualTo(NOW);
        verify(messagePublisher)
                .publish(eq("catalog.events"), eq(event.getId().toString()), publishedMessage.capture());
        EventPublishedMessage message = publishedMessage.getValue();
        assertThat(message.eventId()).isEqualTo(event.getId());
        assertThat(message.organizerId()).isEqualTo(ORGANIZER);
        assertThat(message.category()).isEqualTo("SHOW");
        assertThat(message.city()).isEqualTo("São Paulo");
        assertThat(message.sectors())
                .extracting(PublishedSector::name, PublishedSector::price)
                .containsExactly(tuple("Pista", new BigDecimal("150.00")), tuple("Camarote", new BigDecimal("400.00")));
        assertThat(message.sectors().getFirst().seats())
                .containsExactly(
                        new PublishedSeat(pistaA1.getId(), "A", 1), new PublishedSeat(pistaA2.getId(), "A", 2));
        assertThat(message.sectors().get(1).seats()).containsExactly(new PublishedSeat(camaroteA1.getId(), "A", 1));
    }

    @Test
    void publishingWithoutEveryPriceQueuesNothing() {
        Event event = draft(venue);
        when(eventRepository.findById(event.getId())).thenReturn(Optional.of(event));

        assertThatThrownBy(() -> eventService.publish(ORGANIZER, event.getId()))
                .isInstanceOf(BusinessRuleException.class);
        verifyNoInteractions(messagePublisher);
    }

    @Test
    void onlyTheOrganizerPublishesTheEvent() {
        Event event = draft(venue);
        event.replacePrices(prices(venue));
        when(eventRepository.findById(event.getId())).thenReturn(Optional.of(event));

        assertThatThrownBy(() -> eventService.publish(OTHER_ORGANIZER, event.getId()))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Esse evento é de outro organizador.");
        assertThat(event.isPublished()).isFalse();
        verifyNoInteractions(messagePublisher);
    }

    @Test
    void unknownEventIsNotFound() {
        UUID unknown = UUID.randomUUID();
        when(eventRepository.findById(unknown)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> eventService.publish(ORGANIZER, unknown))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Evento não encontrado.");
    }

    private CreateEventRequest newEvent(WaitingRoomSettings waitingRoom) {
        return new CreateEventRequest(
                venue.getId(), "  Noite do Rock ", " ", EventCategory.SHOW, NOW.plus(30, DAYS), 4, waitingRoom);
    }
}
