package br.dev.erick.soldout.booking.service.lock;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.booking.exception.SeatUnavailableException;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.SeatClaim;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.repository.SeatLockRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.function.IntFunction;
import java.util.stream.IntStream;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * What every seat lock guarantees, against the real Postgres and Redis (RF11, RNF01, docs/02-design.md §5). Each lock
 * runs it in a subclass; a new lock only counts once it passes here.
 */
abstract class SeatLockStrategyContract {

    private static final int SEATS = 160;

    @Autowired
    protected EventSeatRepository seats;

    @Autowired
    protected SeatLockRepository seatLocks;

    @Autowired
    protected Clock clock;

    @Autowired
    private EventSaleRepository sales;

    @Autowired
    private HoldRepository holds;

    @Autowired
    private TransactionTemplate transactions;

    private SeatLockStrategy strategy;
    private UUID eventId;
    private List<UUID> seatIds;

    protected abstract SeatLockStrategy createStrategy();

    @BeforeEach
    void openASaleWithFreshSeats() {
        strategy = createStrategy();
        eventId = UUID.randomUUID();
        seatIds = IntStream.range(0, SEATS).mapToObj(i -> UUID.randomUUID()).toList();
        UUID sectorId = UUID.randomUUID();
        Instant now = clock.instant();
        transactions.executeWithoutResult(status -> {
            sales.save(new EventSale(
                    eventId,
                    UUID.randomUUID(),
                    "Contrato das travas",
                    "Arena Centro",
                    "São Paulo",
                    now.plus(Duration.ofDays(30)),
                    10,
                    false,
                    50,
                    10));
            seats.saveAll(IntStream.range(0, SEATS)
                    .mapToObj(i -> new EventSeat(
                            eventId, seatIds.get(i), sectorId, "Pista", "A", i + 1, new BigDecimal("180.00"), i, now))
                    .toList());
        });
    }

    @Test
    void onlyOneOf500ConcurrentClaimsOnTheSameSeatWins() throws Exception {
        UUID seat = seatIds.getFirst();

        List<Outcome> outcomes = race(500, claim -> List.of(seat));

        List<Outcome> winners = outcomes.stream().filter(Outcome::won).toList();
        assertThat(winners).hasSize(1);
        assertThat(outcomes).filteredOn(outcome -> !outcome.won()).hasSize(499);
        assertThat(holderOf(seat)).isEqualTo(winners.getFirst().holdId());
    }

    @Test
    void overlappingClaimsNeverBothWin() throws Exception {
        for (int round = 0; round < 50; round++) {
            UUID a = seatIds.get(1 + round * 3);
            UUID b = seatIds.get(2 + round * 3);
            UUID c = seatIds.get(3 + round * 3);

            List<Outcome> outcomes = race(2, claim -> claim == 0 ? List.of(a, b) : List.of(b, c));

            assertThat(outcomes).as("round %d", round).filteredOn(Outcome::won).hasSize(1);
        }
    }

    @Test
    void releasedSeatsGoToTheNextBuyer() {
        List<UUID> pair = seatIds.subList(0, 2);
        UUID first = hold(pair, inTenMinutes());
        assertThatThrownBy(() -> hold(pair, inTenMinutes())).isInstanceOf(SeatUnavailableException.class);

        assertThat(release(first)).containsExactlyElementsOf(pair);
        UUID next = hold(pair, inTenMinutes());

        assertThat(holderOf(pair.get(0))).isEqualTo(next);
        assertThat(holderOf(pair.get(1))).isEqualTo(next);
    }

    @Test
    void seatsOfAnExpiredHoldGoBackOnceTheExpirationFreesThem() throws InterruptedException {
        List<UUID> pair = seatIds.subList(0, 2);
        UUID overdue = hold(pair, clock.instant().plusMillis(300));
        // Its time runs out, and with it any lock that lives only as long as the hold
        Thread.sleep(500);

        // Until the expiration job reaches it, the database still has the seats as HELD
        assertThatThrownBy(() -> hold(pair, inTenMinutes())).isInstanceOf(SeatUnavailableException.class);

        // What HoldExpirationService does with each due hold
        release(overdue);
        UUID next = hold(pair, inTenMinutes());

        assertThat(holderOf(pair.getFirst())).isEqualTo(next);
    }

    @Test
    void soldSeatsStaySoldAndGoToNobodyElse() {
        List<UUID> pair = seatIds.subList(0, 2);
        UUID buyer = hold(pair, inTenMinutes());

        List<UUID> sold = transactions.execute(status -> strategy.sell(eventId, buyer));

        assertThat(sold).containsExactlyElementsOf(pair);

        assertThat(release(buyer)).isEmpty();
        assertThatThrownBy(() -> hold(pair, inTenMinutes())).isInstanceOf(SeatUnavailableException.class);
        assertThat(holderOf(pair.getFirst())).isEqualTo(buyer);
        assertThat(seats.findByEventIdOrderByPosition(eventId).subList(0, 2))
                .extracting(EventSeat::getStatus)
                .containsOnly(SeatStatus.SOLD);
        // Nothing left to race for: no lock of the sold seats stays behind in Redis
        assertThat(seatLocks.isLocked(eventId, pair.getFirst())).isFalse();
    }

    /** Starts every claim at the same moment, each on a virtual thread, and waits for all of them. */
    private List<Outcome> race(int claims, IntFunction<List<UUID>> seatsOfClaim) throws Exception {
        CountDownLatch start = new CountDownLatch(1);
        List<Future<Outcome>> futures = new ArrayList<>();
        try (ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor()) {
            for (int claim = 0; claim < claims; claim++) {
                List<UUID> claimed = seatsOfClaim.apply(claim);
                futures.add(executor.submit(() -> {
                    start.await();
                    return attempt(claimed);
                }));
            }
            start.countDown();
            List<Outcome> outcomes = new ArrayList<>();
            for (Future<Outcome> future : futures) {
                outcomes.add(future.get(60, TimeUnit.SECONDS));
            }
            return outcomes;
        }
    }

    private Outcome attempt(List<UUID> claimed) {
        try {
            return new Outcome(hold(claimed, inTenMinutes()), true);
        } catch (SeatUnavailableException taken) {
            return new Outcome(null, false);
        }
    }

    /** A customer of their own holds the seats, the way HoldService does: the hold row and the lock in one transaction. */
    private UUID hold(List<UUID> claimed, Instant until) {
        return transactions.execute(status -> {
            Hold hold = holds.save(
                    Hold.start(eventId, UUID.randomUUID(), UUID.randomUUID().toString(), clock.instant(), until));
            strategy.hold(new SeatClaim(eventId, hold.getId(), claimed, until));
            return hold.getId();
        });
    }

    private List<UUID> release(UUID holdId) {
        return transactions.execute(status -> strategy.release(eventId, holdId));
    }

    private UUID holderOf(UUID seatId) {
        return seats.findByEventIdOrderByPosition(eventId).stream()
                .filter(seat -> seat.getSeatId().equals(seatId))
                .findFirst()
                .orElseThrow()
                .getHoldId();
    }

    private Instant inTenMinutes() {
        return clock.instant().plus(Duration.ofMinutes(10));
    }

    private record Outcome(UUID holdId, boolean won) {}
}
