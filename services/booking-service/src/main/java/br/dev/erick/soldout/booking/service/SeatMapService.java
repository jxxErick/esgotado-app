package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.SeatMapResponse;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The seat map with the status of every seat (RF07). */
@Service
public class SeatMapService {

    private final EventSaleRepository sales;
    private final EventSeatRepository seats;

    public SeatMapService(EventSaleRepository sales, EventSeatRepository seats) {
        this.sales = sales;
        this.seats = seats;
    }

    @Transactional(readOnly = true)
    public SeatMapResponse seatMap(UUID eventId) {
        EventSale sale =
                sales.findById(eventId).orElseThrow(() -> new NotFoundException(EventSaleService.SALE_NOT_FOUND));
        return SeatMapResponse.of(sale, seats.findByEventIdOrderByPosition(eventId));
    }
}
