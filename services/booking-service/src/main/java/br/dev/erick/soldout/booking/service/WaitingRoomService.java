package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.config.WaitingRoomProperties;
import br.dev.erick.soldout.booking.dto.WaitingRoomResponse;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.QueueSpot;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.WaitingRoomRepository;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.springframework.stereotype.Service;

/**
 * The waiting room of an event with a virtual queue (RF24, RF25): taking a place, watching it move and getting the
 * pass once the customer's batch goes in.
 */
@Service
public class WaitingRoomService {

    /** Far back in the line, the screen still hears about its place at least this often. */
    private static final Duration LONGEST_RETRY = Duration.ofSeconds(30);

    private final EventSaleRepository sales;
    private final WaitingRoomRepository waitingRoom;
    private final QueuePassService passes;
    private final WaitingRoomProperties properties;
    private final Clock clock;

    public WaitingRoomService(
            EventSaleRepository sales,
            WaitingRoomRepository waitingRoom,
            QueuePassService passes,
            WaitingRoomProperties properties,
            Clock clock) {
        this.sales = sales;
        this.waitingRoom = waitingRoom;
        this.passes = passes;
        this.properties = properties;
        this.clock = clock;
    }

    /** Joining again keeps the place already taken; a customer already let in gets the pass again. */
    public WaitingRoomResponse join(UUID eventId, UUID customerId) {
        Instant now = clock.instant();
        EventSale sale = waitingRoomOf(eventId, now);
        return view(sale, customerId, waitingRoom.join(sale, customerId, now));
    }

    /** The place in line and the expected wait, or the pass (RF24). */
    public WaitingRoomResponse status(UUID eventId, UUID customerId) {
        Instant now = clock.instant();
        EventSale sale = waitingRoomOf(eventId, now);
        QueueSpot spot = waitingRoom.spotOf(eventId, customerId, now);
        if (!spot.isAdmitted() && !spot.isInLine()) {
            throw new NotFoundException("Você não está na fila deste evento.");
        }
        return view(sale, customerId, spot);
    }

    private EventSale waitingRoomOf(UUID eventId, Instant now) {
        EventSale sale =
                sales.findById(eventId).orElseThrow(() -> new NotFoundException(EventSaleService.SALE_NOT_FOUND));
        if (sale.isOverAt(now)) {
            throw new BusinessRuleException("As vendas deste evento já terminaram.");
        }
        if (!sale.isWaitingRoomEnabled()) {
            throw new BusinessRuleException("Este evento não tem fila: é só escolher os assentos no mapa.");
        }
        return sale;
    }

    private WaitingRoomResponse view(EventSale sale, UUID customerId, QueueSpot spot) {
        if (spot.isAdmitted()) {
            String pass = passes.issue(sale.getId(), customerId, spot.passExpiresAt());
            return WaitingRoomResponse.admitted(sale.getId(), pass, spot.passExpiresAt());
        }
        // The next batch goes once the admission lock runs out, at the job's next round
        Duration untilNextBatch = spot.untilNextBatch().plus(properties.admissionTick());
        long batchesAhead = (spot.position() - 1) / sale.getAdmissionBatchSize();
        Duration interval = Duration.ofSeconds(sale.getAdmissionIntervalSeconds());
        Duration estimatedWait = untilNextBatch.plus(interval.multipliedBy(batchesAhead));
        // Again after about half the wait, in whole batches: the screen never misses the customer's own batch, and the
        // line does not ask all at once after every batch. At the sale opening, 5,000 screens asking after each batch
        // made almost four times the requests of the sale without a line (docs/02-design.md §14)
        Duration retryAfter = wholeSeconds(untilNextBatch.plus(interval.multipliedBy(batchesAhead / 2)));
        return WaitingRoomResponse.waiting(
                sale.getId(),
                spot.position(),
                wholeSeconds(estimatedWait),
                retryAfter.compareTo(LONGEST_RETRY) > 0 ? LONGEST_RETRY : retryAfter);
    }

    /** Rounded up, and never zero: asking again right away only finds the same answer. */
    private static Duration wholeSeconds(Duration duration) {
        return Duration.ofSeconds(Math.max(1, (duration.toMillis() + 999) / 1000));
    }
}
