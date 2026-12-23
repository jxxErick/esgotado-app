package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.camarote;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.pista;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.prices;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.seat;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.venue;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.withId;
import static java.time.temporal.ChronoUnit.DAYS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.model.EventDetails;
import br.dev.erick.soldout.catalog.model.OutboxMessage;
import br.dev.erick.soldout.catalog.model.Venue;
import br.dev.erick.soldout.catalog.model.WaitingRoom;
import br.dev.erick.soldout.catalog.repository.EventRepository;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import br.dev.erick.soldout.catalog.repository.SeatRepository;
import br.dev.erick.soldout.contract.MessageContract;
import io.micrometer.tracing.Tracer;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.mockito.ArgumentCaptor;
import org.mockito.Captor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import tools.jackson.databind.json.JsonMapper;

/** The JSON the catalog leaves in the outbox follows the contract booking reads (docs/02-design.md §4). */
@ExtendWith(MockitoExtension.class)
class PublishedMessagesContractTest {

    @Mock
    private EventRepository events;

    @Mock
    private SeatRepository seats;

    @Mock
    private VenueService venues;

    @Mock
    private OutboxMessageRepository outbox;

    @Captor
    private ArgumentCaptor<OutboxMessage> sent;

    /** Booking does not read the category, so a new one missing from the contract would only show up here. */
    @ParameterizedTest
    @EnumSource
    void eventPublished(EventCategory category) {
        OutboxMessagePublisher publisher =
                new OutboxMessagePublisher(outbox, JsonMapper.builder().build(), new TraceHandoff(Tracer.NOOP), CLOCK);
        EventService service = new EventService(events, seats, venues, publisher, CLOCK);
        Venue venue = venue();
        EventDetails details =
                new EventDetails("Noite do Rock", null, category, NOW.plus(30, DAYS), 4, WaitingRoom.off());
        Event event = withId(Event.draft(ORGANIZER, venue, details, NOW));
        event.replacePrices(prices(venue));
        when(events.findById(event.getId())).thenReturn(Optional.of(event));
        when(seats.findAllOfVenueInMapOrder(venue.getId()))
                .thenReturn(List.of(seat(pista(venue), "A", 1), seat(camarote(venue), "A", 1)));

        service.publish(ORGANIZER, event.getId());

        verify(outbox).save(sent.capture());
        assertThat(sent.getValue().getMessageType()).isEqualTo("EventPublished");
        assertThat(MessageContract.of("EventPublished")
                        .violations(sent.getValue().getPayload()))
                .isEmpty();
    }
}
