package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CAMAROTE;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.PISTA;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.SalesReportResponse;
import br.dev.erick.soldout.booking.dto.SalesReportResponse.SeatTotals;
import br.dev.erick.soldout.booking.dto.SalesReportResponse.SectorReport;
import br.dev.erick.soldout.booking.exception.ForbiddenException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.model.SectorRevenue;
import br.dev.erick.soldout.booking.model.SectorSeatCount;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class SalesReportServiceTest {

    private static final BigDecimal PISTA_PRICE = new BigDecimal("180.00");
    private static final BigDecimal CAMAROTE_PRICE = new BigDecimal("450.00");

    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final EventSeatRepository seats = mock(EventSeatRepository.class);
    private final CustomerOrderRepository orders = mock(CustomerOrderRepository.class);
    private final SalesReportService service = new SalesReportService(sales, seats, orders);

    @Test
    void addsUpTheSeatsAndThePaidMoneyPerSectorAndInAll() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));
        // The camarote comes back first from the database, but the pista was published first
        when(seats.countBySectorAndStatus(EVENT_ID))
                .thenReturn(List.of(
                        count(CAMAROTE, "Camarote", CAMAROTE_PRICE, 3, SeatStatus.AVAILABLE, 2),
                        count(PISTA, "Pista", PISTA_PRICE, 0, SeatStatus.SOLD, 2),
                        count(PISTA, "Pista", PISTA_PRICE, 1, SeatStatus.HELD, 1),
                        count(PISTA, "Pista", PISTA_PRICE, 2, SeatStatus.AVAILABLE, 3)));
        when(orders.revenueBySector(EVENT_ID))
                .thenReturn(List.of(new SectorRevenue(PISTA, 2, 1, new BigDecimal("270.00"), new BigDecimal("27.00"))));
        when(orders.countByEventIdAndStatus(EVENT_ID, OrderStatus.CONFIRMED)).thenReturn(1L);

        SalesReportResponse report = service.report(EVENT_ID, ORGANIZER);

        assertThat(report.title()).isEqualTo("Banda X — Turnê 2027");
        assertThat(report.seats()).isEqualTo(new SeatTotals(8, 5, 1, 2));
        assertThat(report.confirmedOrders()).isEqualTo(1);
        assertThat(report.ticketsSold()).isEqualTo(2);
        assertThat(report.halfPriceTickets()).isEqualTo(1);
        assertThat(report.ticketRevenue()).isEqualByComparingTo("270.00");
        assertThat(report.serviceFees()).isEqualByComparingTo("27.00");
        assertThat(report.sectors())
                .containsExactly(
                        new SectorReport(
                                PISTA,
                                "Pista",
                                PISTA_PRICE,
                                new SeatTotals(6, 3, 1, 2),
                                2,
                                1,
                                new BigDecimal("270.00"),
                                new BigDecimal("27.00")),
                        new SectorReport(
                                CAMAROTE,
                                "Camarote",
                                CAMAROTE_PRICE,
                                new SeatTotals(2, 2, 0, 0),
                                0,
                                0,
                                BigDecimal.ZERO,
                                BigDecimal.ZERO));
    }

    @Test
    void showsTheEventOnlyToItsOwnOrganizer() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.of(sale()));

        assertThatThrownBy(() -> service.report(EVENT_ID, UUID.randomUUID()))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Esse evento é de outro organizador.");
        verifyNoInteractions(seats, orders);
    }

    @Test
    void saysSoWhenTheSaleHasNotArrived() {
        when(sales.findById(EVENT_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.report(EVENT_ID, ORGANIZER))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Não há vendas abertas para esse evento.");
    }

    private static SectorSeatCount count(
            UUID sectorId, String name, BigDecimal price, int firstPosition, SeatStatus status, long seats) {
        return new SectorSeatCount(sectorId, name, price, firstPosition, status, seats);
    }
}
