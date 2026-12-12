package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.groups.Tuple.tuple;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyIterable;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.dto.EventPublishedMessage.PublishedSeat;
import br.dev.erick.soldout.booking.dto.EventPublishedMessage.PublishedSector;
import br.dev.erick.soldout.booking.dto.EventPublishedMessage.WaitingRoom;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.ProcessedMessageRepository;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

class EventSaleServiceTest {

    private static final UUID MESSAGE_ID = UUID.randomUUID();

    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final EventSeatRepository seats = mock(EventSeatRepository.class);
    private final ProcessedMessageRepository processedMessages = mock(ProcessedMessageRepository.class);
    private final EventSaleService service = new EventSaleService(sales, seats, processedMessages, CLOCK);

    private final EventPublishedMessage message = new EventPublishedMessage(
            UUID.randomUUID(),
            UUID.randomUUID(),
            "Banda X — Turnê 2027",
            "Arena Centro",
            "São Paulo",
            NOW.plus(Duration.ofDays(100)),
            4,
            new WaitingRoom(true, 50, 10),
            List.of(
                    new PublishedSector(
                            UUID.randomUUID(),
                            "Pista",
                            new BigDecimal("180.00"),
                            List.of(
                                    new PublishedSeat(UUID.randomUUID(), "A", 1),
                                    new PublishedSeat(UUID.randomUUID(), "A", 2))),
                    new PublishedSector(
                            UUID.randomUUID(),
                            "Camarote",
                            new BigDecimal("450.00"),
                            List.of(new PublishedSeat(UUID.randomUUID(), "A", 1)))));

    @Test
    @SuppressWarnings("unchecked")
    void opensTheSaleWithEverySeatAvailableInMapOrder() {
        when(processedMessages.markProcessed(MESSAGE_ID, "EventPublished", NOW)).thenReturn(1);

        service.openSale(MESSAGE_ID, message);

        ArgumentCaptor<EventSale> sale = ArgumentCaptor.forClass(EventSale.class);
        verify(sales).save(sale.capture());
        assertThat(sale.getValue().getId()).isEqualTo(message.eventId());
        assertThat(sale.getValue().getMaxSeatsPerOrder()).isEqualTo(4);
        assertThat(sale.getValue().isWaitingRoomEnabled()).isTrue();

        ArgumentCaptor<List<EventSeat>> inventory = ArgumentCaptor.forClass(List.class);
        verify(seats).saveAll(inventory.capture());
        assertThat(inventory.getValue())
                .extracting(
                        EventSeat::getSectorName,
                        EventSeat::getRowLabel,
                        EventSeat::getNumber,
                        EventSeat::getPrice,
                        EventSeat::getPosition,
                        EventSeat::getStatus)
                .containsExactly(
                        tuple("Pista", "A", 1, new BigDecimal("180.00"), 0, SeatStatus.AVAILABLE),
                        tuple("Pista", "A", 2, new BigDecimal("180.00"), 1, SeatStatus.AVAILABLE),
                        tuple("Camarote", "A", 1, new BigDecimal("450.00"), 2, SeatStatus.AVAILABLE));
        assertThat(inventory.getValue())
                .allSatisfy(seat -> assertThat(seat.getEventId()).isEqualTo(message.eventId()));
    }

    @Test
    void changesNothingForAMessageItAlreadyApplied() {
        when(processedMessages.markProcessed(MESSAGE_ID, "EventPublished", NOW)).thenReturn(0);

        service.openSale(MESSAGE_ID, message);

        verify(sales, never()).save(any());
        verify(seats, never()).saveAll(anyIterable());
    }

    @Test
    void changesNothingForAnEventAlreadyOnSale() {
        when(processedMessages.markProcessed(MESSAGE_ID, "EventPublished", NOW)).thenReturn(1);
        when(sales.existsById(message.eventId())).thenReturn(true);

        service.openSale(MESSAGE_ID, message);

        verify(sales, never()).save(any());
        verify(seats, never()).saveAll(anyIterable());
    }
}
