package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.SeatStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** The seat map of an event with the status of every seat, sector by sector in the catalog's order (RF07). */
public record SeatMapResponse(
        UUID eventId,
        String title,
        String venueName,
        String city,
        Instant startsAt,
        int maxSeatsPerOrder,
        List<SectorSeats> sectors) {

    /** @param seats in map order: row by row, number by number */
    public static SeatMapResponse of(EventSale sale, List<EventSeat> seats) {
        Map<UUID, List<EventSeat>> seatsBySector = new LinkedHashMap<>();
        seats.forEach(seat -> seatsBySector
                .computeIfAbsent(seat.getSectorId(), sectorId -> new ArrayList<>())
                .add(seat));
        return new SeatMapResponse(
                sale.getId(),
                sale.getTitle(),
                sale.getVenueName(),
                sale.getCity(),
                sale.getStartsAt(),
                sale.getMaxSeatsPerOrder(),
                seatsBySector.values().stream().map(SectorSeats::of).toList());
    }

    public record SectorSeats(UUID sectorId, String name, BigDecimal price, int availableSeats, List<SeatState> seats) {

        static SectorSeats of(List<EventSeat> seats) {
            EventSeat first = seats.getFirst();
            int available = (int) seats.stream()
                    .filter(seat -> seat.getStatus() == SeatStatus.AVAILABLE)
                    .count();
            return new SectorSeats(
                    first.getSectorId(),
                    first.getSectorName(),
                    first.getPrice(),
                    available,
                    seats.stream().map(SeatState::of).toList());
        }
    }

    public record SeatState(UUID seatId, String row, int number, SeatStatus status) {

        static SeatState of(EventSeat seat) {
            return new SeatState(seat.getSeatId(), seat.getRowLabel(), seat.getNumber(), seat.getStatus());
        }
    }
}
