package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.camarote;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.draft;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.pista;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.prices;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.seat;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.venue;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.OutboxMessage;
import br.dev.erick.soldout.catalog.model.Venue;
import br.dev.erick.soldout.catalog.repository.EventRepository;
import br.dev.erick.soldout.catalog.repository.OutboxMessageRepository;
import br.dev.erick.soldout.catalog.repository.SeatRepository;
import br.dev.erick.soldout.contract.MessageContract;
import io.micrometer.tracing.Tracer;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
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

    @Test
    void eventPublished() {
        OutboxMessagePublisher publisher =
                new OutboxMessagePublisher(outbox, JsonMapper.builder().build(), new TraceHandoff(Tracer.NOOP), CLOCK);
        EventService service = new EventService(events, seats, venues, publisher, CLOCK);
        Venue venue = venue();
        Event event = draft(venue);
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
