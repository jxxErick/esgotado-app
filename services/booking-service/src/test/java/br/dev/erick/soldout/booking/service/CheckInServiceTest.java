package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.checkedIn;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static br.dev.erick.soldout.booking.model.ModelFixtures.ticket;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.tuple;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.CheckInEventResponse;
import br.dev.erick.soldout.booking.dto.CheckInRequest;
import br.dev.erick.soldout.booking.dto.CheckInResponse;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.CheckInResult;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.TicketClaims;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.TicketRepository;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.security.GeneralSecurityException;
import java.security.KeyPairGenerator;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class CheckInServiceTest {

    private static final String GATE = "Portão A";

    private final TicketRepository tickets = mock(TicketRepository.class);
    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final Ed25519TicketCodec codec;
    private final SimpleMeterRegistry registry = new SimpleMeterRegistry();
    private final CheckInService service;
    private final CustomerOrder order = pendingOrder(activeHold(CUSTOMER));

    CheckInServiceTest() throws GeneralSecurityException {
        codec = codecWithNewKeys();
        service = new CheckInService(tickets, sales, codec, new BookingMetrics(registry), CLOCK);
    }

    @BeforeEach
    void eventOnSale() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
    }

    @Test
    void letsAValidTicketInAndShowsItsSeat() {
        UUID ticketId = UUID.randomUUID();
        String code = codec.sign(new TicketClaims(ticketId, EVENT_ID));
        when(tickets.findById(ticketId)).thenReturn(Optional.of(ticket(ticketId, order, 0, code)));
        when(tickets.checkIn(ticketId, NOW, GATE)).thenReturn(1);

        // A USB reader types the code and an Enter; the gate's name comes as the staff typed it
        CheckInResponse answer = service.checkIn(new CheckInRequest(EVENT_ID, "  Portão A ", code + "\n"));

        assertThat(answer.result()).isEqualTo(CheckInResult.VALID);
        assertThat(answer.reason()).isNull();
        assertThat(answer)
                .extracting(
                        CheckInResponse::ticketId,
                        CheckInResponse::eventTitle,
                        CheckInResponse::sectorName,
                        CheckInResponse::row,
                        CheckInResponse::number,
                        CheckInResponse::ticketType,
                        CheckInResponse::checkedInAt,
                        CheckInResponse::checkedInGate)
                .containsExactly(ticketId, sale().getTitle(), "Pista", "A", 1, TicketType.FULL, NOW, GATE);
        assertThat(registry.counter("soldout.checkins", "result", "valid").count())
                .isEqualTo(1);
    }

    @Test
    void aTicketThatAlreadyWentInSaysWhenAndThroughWhichGate() {
        UUID ticketId = UUID.randomUUID();
        String code = codec.sign(new TicketClaims(ticketId, EVENT_ID));
        Instant firstRead = NOW.minus(Duration.ofMinutes(7));
        when(tickets.findById(ticketId))
                .thenReturn(Optional.of(ticket(ticketId, order, 1, code)))
                .thenReturn(Optional.of(checkedIn(ticket(ticketId, order, 1, code), firstRead, "Portão B")));
        when(tickets.checkIn(ticketId, NOW, GATE)).thenReturn(0);

        CheckInResponse answer = service.checkIn(new CheckInRequest(EVENT_ID, GATE, code));

        assertThat(answer)
                .extracting(
                        CheckInResponse::result,
                        CheckInResponse::ticketType,
                        CheckInResponse::checkedInAt,
                        CheckInResponse::checkedInGate)
                .containsExactly(CheckInResult.ALREADY_USED, TicketType.HALF, firstRead, "Portão B");
    }

    @Test
    void aQrThatIsNotOursOrWasEditedIsInvalid() throws GeneralSecurityException {
        String ours = codec.sign(new TicketClaims(UUID.randomUUID(), EVENT_ID));
        String another = codec.sign(new TicketClaims(UUID.randomUUID(), EVENT_ID));
        // Another ticket's claims under this one's signature
        String edited = another.substring(0, another.indexOf('.')) + ours.substring(ours.indexOf('.'));
        String signedElsewhere = codecWithNewKeys().sign(new TicketClaims(UUID.randomUUID(), EVENT_ID));

        for (String code : List.of("https://example.com/promo", edited, signedElsewhere)) {
            assertThat(service.checkIn(new CheckInRequest(EVENT_ID, GATE, code)))
                    .extracting(CheckInResponse::result, CheckInResponse::reason, CheckInResponse::ticketId)
                    .containsExactly(CheckInResult.INVALID, CheckInService.NOT_OURS, null);
        }
        verifyNoInteractions(tickets);
    }

    @Test
    void aTicketOfAnotherEventSaysWhichEventItIsFor() {
        UUID otherEventId = UUID.randomUUID();
        EventSale nextWeek = new EventSale(
                otherEventId,
                ORGANIZER,
                "Banda X — Show extra",
                "Arena Centro",
                "São Paulo",
                NOW.plus(Duration.ofDays(107)),
                4,
                false,
                50,
                10);
        when(sales.findById(otherEventId)).thenReturn(Optional.of(nextWeek));
        UUID ticketId = UUID.randomUUID();

        CheckInResponse answer = service.checkIn(
                new CheckInRequest(EVENT_ID, GATE, codec.sign(new TicketClaims(ticketId, otherEventId))));

        assertThat(answer)
                .extracting(
                        CheckInResponse::result,
                        CheckInResponse::reason,
                        CheckInResponse::ticketId,
                        CheckInResponse::eventId,
                        CheckInResponse::eventTitle,
                        CheckInResponse::startsAt)
                .containsExactly(
                        CheckInResult.INVALID,
                        CheckInService.ANOTHER_EVENT,
                        ticketId,
                        otherEventId,
                        "Banda X — Show extra",
                        nextWeek.getStartsAt());
        verify(tickets, never()).checkIn(any(), any(), any());
    }

    @Test
    void aSignedCodeWithNoTicketBehindItIsInvalid() {
        UUID ticketId = UUID.randomUUID();
        when(tickets.findById(ticketId)).thenReturn(Optional.empty());

        assertThat(service.checkIn(
                        new CheckInRequest(EVENT_ID, GATE, codec.sign(new TicketClaims(ticketId, EVENT_ID)))))
                .extracting(CheckInResponse::result, CheckInResponse::reason)
                .containsExactly(CheckInResult.INVALID, CheckInService.UNKNOWN_TICKET);
        verify(tickets, never()).checkIn(any(), any(), any());
    }

    @Test
    void aGateWorkingAnEventThatIsNotOnSaleIsToldSo() {
        UUID unknown = UUID.randomUUID();
        when(sales.findById(unknown)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.checkIn(new CheckInRequest(unknown, GATE, "anything")))
                .isInstanceOf(NotFoundException.class)
                .hasMessage(EventSaleService.SALE_NOT_FOUND);
        verifyNoInteractions(tickets);
    }

    @Test
    void listsTheShowThatStartedAFewHoursAgoAndTheNextOnes() {
        when(sales.findTop50ByStartsAtAfterOrderByStartsAtAsc(NOW.minus(Duration.ofHours(12))))
                .thenReturn(List.of(sale()));

        assertThat(service.events())
                .extracting(CheckInEventResponse::eventId, CheckInEventResponse::title)
                .containsExactly(tuple(EVENT_ID, sale().getTitle()));
    }

    private static Ed25519TicketCodec codecWithNewKeys() throws GeneralSecurityException {
        return new Ed25519TicketCodec(
                KeyPairGenerator.getInstance("Ed25519").generateKeyPair(),
                JsonMapper.builder().build());
    }
}
