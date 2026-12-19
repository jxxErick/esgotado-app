package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.dto.EventPublishedMessage.PublishedSeat;
import br.dev.erick.soldout.booking.dto.EventPublishedMessage.PublishedSector;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.ProcessedMessageRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Opens the sales of a published event: the local copy of the event and one row per seat (T2.2). */
@Service
public class EventSaleService {

    static final String SALE_NOT_FOUND = "Não há vendas abertas para esse evento.";
    static final String OTHER_ORGANIZER = "Esse evento é de outro organizador.";

    private static final Logger log = LoggerFactory.getLogger(EventSaleService.class);

    private final EventSaleRepository sales;
    private final EventSeatRepository seats;
    private final ProcessedMessageRepository processedMessages;
    private final Clock clock;

    public EventSaleService(
            EventSaleRepository sales,
            EventSeatRepository seats,
            ProcessedMessageRepository processedMessages,
            Clock clock) {
        this.sales = sales;
        this.seats = seats;
        this.processedMessages = processedMessages;
        this.clock = clock;
    }

    /**
     * Applies the message exactly once (RNF03): its id goes into the inbox in the same transaction as the sale, so a
     * repeated delivery finds it there and changes nothing.
     */
    @Transactional
    public void openSale(UUID messageId, EventPublishedMessage message) {
        Instant now = clock.instant();
        if (processedMessages.markProcessed(messageId, EventPublishedMessage.TYPE, now) == 0) {
            log.info("Message {} was already applied; skipping it", messageId);
            return;
        }
        if (sales.existsById(message.eventId())) {
            log.warn("Event {} is already on sale; message {} changes nothing", message.eventId(), messageId);
            return;
        }
        sales.save(saleOf(message));
        seats.saveAll(inventoryOf(message, now));
        log.info("Sales open for event {} with {} seats", message.eventId(), message.seatCount());
    }

    private static EventSale saleOf(EventPublishedMessage message) {
        EventPublishedMessage.WaitingRoom waitingRoom = message.waitingRoom();
        return new EventSale(
                message.eventId(),
                message.organizerId(),
                message.title(),
                message.venueName(),
                message.city(),
                message.startsAt(),
                message.maxSeatsPerOrder(),
                waitingRoom.enabled(),
                waitingRoom.batchSize(),
                waitingRoom.intervalSeconds());
    }

    /** Every seat starts AVAILABLE, numbered in the order the catalog lays out the map. */
    private static List<EventSeat> inventoryOf(EventPublishedMessage message, Instant now) {
        List<EventSeat> inventory = new ArrayList<>(message.seatCount());
        for (PublishedSector sector : message.sectors()) {
            for (PublishedSeat seat : sector.seats()) {
                inventory.add(new EventSeat(
                        message.eventId(),
                        seat.seatId(),
                        sector.sectorId(),
                        sector.name(),
                        seat.row(),
                        seat.number(),
                        sector.price(),
                        inventory.size(),
                        now));
            }
        }
        return inventory;
    }
}
