package br.dev.erick.soldout.booking.dto;

import static java.util.Comparator.comparingInt;
import static java.util.function.Function.identity;
import static java.util.stream.Collectors.groupingBy;
import static java.util.stream.Collectors.toMap;

import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.model.SectorRevenue;
import br.dev.erick.soldout.booking.model.SectorSeatCount;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;

/**
 * The organizer's sales panel of one event (RF27): the seats by status and what the paid orders brought in, per sector
 * and in all. {@code ticketRevenue} is the price of the tickets; the service fees come apart.
 */
public record SalesReportResponse(
        UUID eventId,
        String title,
        Instant startsAt,
        SeatTotals seats,
        long confirmedOrders,
        long ticketsSold,
        long halfPriceTickets,
        BigDecimal ticketRevenue,
        BigDecimal serviceFees,
        List<SectorReport> sectors) {

    public SalesReportResponse {
        sectors = List.copyOf(sectors);
    }

    public static SalesReportResponse of(
            EventSale sale, List<SectorSeatCount> counts, List<SectorRevenue> revenue, long confirmedOrders) {
        Map<UUID, SectorRevenue> revenueBySector = revenue.stream().collect(toMap(SectorRevenue::sectorId, identity()));
        List<SectorReport> sectors = counts.stream().collect(groupingBy(SectorSeatCount::sectorId)).values().stream()
                .sorted(comparingInt(SalesReportResponse::firstPosition))
                .map(rows -> SectorReport.of(rows, revenueBySector))
                .toList();
        return new SalesReportResponse(
                sale.getId(),
                sale.getTitle(),
                sale.getStartsAt(),
                SeatTotals.sum(sectors.stream().map(SectorReport::seats).toList()),
                confirmedOrders,
                sectors.stream().mapToLong(SectorReport::ticketsSold).sum(),
                sectors.stream().mapToLong(SectorReport::halfPriceTickets).sum(),
                sum(sectors, SectorReport::ticketRevenue),
                sum(sectors, SectorReport::serviceFees),
                sectors);
    }

    /** Sectors come in the order the catalog published them, like the seat map. */
    private static int firstPosition(List<SectorSeatCount> rows) {
        return rows.stream().mapToInt(SectorSeatCount::firstPosition).min().orElse(Integer.MAX_VALUE);
    }

    private static BigDecimal sum(List<SectorReport> sectors, Function<SectorReport, BigDecimal> amount) {
        return sectors.stream().map(amount).reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    public record SeatTotals(long total, long available, long held, long sold) {

        static SeatTotals of(List<SectorSeatCount> rows) {
            long available = countOf(rows, SeatStatus.AVAILABLE);
            long held = countOf(rows, SeatStatus.HELD);
            long sold = countOf(rows, SeatStatus.SOLD);
            return new SeatTotals(available + held + sold, available, held, sold);
        }

        static SeatTotals sum(List<SeatTotals> parts) {
            return new SeatTotals(
                    parts.stream().mapToLong(SeatTotals::total).sum(),
                    parts.stream().mapToLong(SeatTotals::available).sum(),
                    parts.stream().mapToLong(SeatTotals::held).sum(),
                    parts.stream().mapToLong(SeatTotals::sold).sum());
        }

        private static long countOf(List<SectorSeatCount> rows, SeatStatus status) {
            return rows.stream()
                    .filter(row -> row.status() == status)
                    .mapToLong(SectorSeatCount::seats)
                    .sum();
        }
    }

    public record SectorReport(
            UUID sectorId,
            String name,
            BigDecimal price,
            SeatTotals seats,
            long ticketsSold,
            long halfPriceTickets,
            BigDecimal ticketRevenue,
            BigDecimal serviceFees) {

        static SectorReport of(List<SectorSeatCount> rows, Map<UUID, SectorRevenue> revenueBySector) {
            SectorSeatCount first = rows.getFirst();
            SectorRevenue revenue =
                    revenueBySector.getOrDefault(first.sectorId(), SectorRevenue.none(first.sectorId()));
            return new SectorReport(
                    first.sectorId(),
                    first.sectorName(),
                    first.price(),
                    SeatTotals.of(rows),
                    revenue.tickets(),
                    revenue.halfPriceTickets(),
                    revenue.ticketRevenue(),
                    revenue.serviceFees());
        }
    }
}
