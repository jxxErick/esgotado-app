package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A3;
import static br.dev.erick.soldout.booking.model.ModelFixtures.B1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.camaroteSeat;
import static br.dev.erick.soldout.booking.model.ModelFixtures.heldBy;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pistaSeat;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.groups.Tuple.tuple;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.SeatMapResponse;
import br.dev.erick.soldout.booking.dto.SeatMapResponse.SeatState;
import br.dev.erick.soldout.booking.dto.SeatMapResponse.SectorSeats;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class SeatMapServiceTest {

    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final EventSeatRepository seats = mock(EventSeatRepository.class);
    private final SeatMapService service = new SeatMapService(sales, seats);

    @Test
    void groupsTheSeatsBySectorInMapOrderAndCountsTheFreeOnes() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        when(seats.findByEventIdOrderByPosition(EVENT_ID))
                .thenReturn(List.of(
                        pistaSeat(A1, 1),
                        heldBy(pistaSeat(A2, 2), UUID.randomUUID()),
                        pistaSeat(A3, 3),
                        camaroteSeat(B1, 1)));

        SeatMapResponse map = service.seatMap(EVENT_ID);

        assertThat(map.title()).isEqualTo("Banda X — Turnê 2027");
        assertThat(map.maxSeatsPerOrder()).isEqualTo(4);
        assertThat(map.sectors())
                .extracting(SectorSeats::name, SectorSeats::price, SectorSeats::availableSeats)
                .containsExactly(
                        tuple("Pista", new BigDecimal("180.00"), 2), tuple("Camarote", new BigDecimal("450.00"), 1));
        assertThat(map.sectors().getFirst().seats())
                .extracting(SeatState::seatId, SeatState::row, SeatState::number, SeatState::status)
                .containsExactly(
                        tuple(A1, "A", 1, SeatStatus.AVAILABLE),
                        tuple(A2, "A", 2, SeatStatus.HELD),
                        tuple(A3, "A", 3, SeatStatus.AVAILABLE));
    }

    @Test
    void saysWhenTheEventIsNotOnSale() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.seatMap(EVENT_ID))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Não há vendas abertas para esse evento.");
    }
}
