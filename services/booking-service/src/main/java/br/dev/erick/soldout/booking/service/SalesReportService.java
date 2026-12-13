package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.SalesReportResponse;
import br.dev.erick.soldout.booking.exception.ForbiddenException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.repository.CustomerOrderRepository;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The organizer's sales panel (RF27). Only the event's own organizer sees it (RF06). */
@Service
public class SalesReportService {

    private final EventSaleRepository sales;
    private final EventSeatRepository seats;
    private final CustomerOrderRepository orders;

    public SalesReportService(EventSaleRepository sales, EventSeatRepository seats, CustomerOrderRepository orders) {
        this.sales = sales;
        this.seats = seats;
        this.orders = orders;
    }

    @Transactional(readOnly = true)
    public SalesReportResponse report(UUID eventId, UUID organizerId) {
        EventSale sale =
                sales.findById(eventId).orElseThrow(() -> new NotFoundException(EventSaleService.SALE_NOT_FOUND));
        if (!sale.isOrganizedBy(organizerId)) {
            throw new ForbiddenException("Esse evento é de outro organizador.");
        }
        return SalesReportResponse.of(
                sale,
                seats.countBySectorAndStatus(eventId),
                orders.revenueBySector(eventId),
                orders.countByEventIdAndStatus(eventId, OrderStatus.CONFIRMED));
    }
}
