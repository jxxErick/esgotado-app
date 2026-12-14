package br.dev.erick.soldout.booking.repository;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import br.dev.erick.soldout.booking.IntegrationTest;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.QueueSpot;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.stream.LongStream;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/**
 * The waiting room against a real Redis (T6.5). Each test has an event of its own, and time comes in as an argument,
 * except for the admission lock, which Redis itself lets run out.
 */
@IntegrationTest
class WaitingRoomRepositoryTest {

    @Autowired
    private WaitingRoomRepository waitingRoom;

    private final Instant now = Instant.now().truncatedTo(ChronoUnit.MILLIS);
    private final Instant passUntil = now.plus(Duration.ofMinutes(15));
    private final UUID ana = UUID.randomUUID();
    private final UUID bia = UUID.randomUUID();
    private final UUID caio = UUID.randomUUID();

    @Test
    void theLineKeepsTheOrderOfArrivalAndJoiningAgainKeepsThePlace() {
        EventSale sale = waitingRoomSale(2, 10);

        assertThat(waitingRoom.join(sale, ana, now).position()).isEqualTo(1);
        assertThat(waitingRoom.join(sale, bia, now).position()).isEqualTo(2);
        assertThat(waitingRoom.join(sale, caio, now).position()).isEqualTo(3);
        assertThat(waitingRoom.join(sale, ana, now).position()).isEqualTo(1);

        assertThat(waitingRoom.spotOf(sale.getId(), caio, now).position()).isEqualTo(3);
        QueueSpot stranger = waitingRoom.spotOf(sale.getId(), UUID.randomUUID(), now);
        assertThat(stranger.isInLine()).isFalse();
        assertThat(stranger.isAdmitted()).isFalse();
    }

    @Test
    void eachBatchLetsTheFirstOfTheLineInWithAPass() {
        EventSale sale = waitingRoomSale(2, 10);
        Stream.of(ana, bia, caio).forEach(customer -> waitingRoom.join(sale, customer, now));

        assertThat(waitingRoom.admitNextBatch(sale, now, passUntil)).containsExactly(ana, bia);

        assertThat(waitingRoom.spotOf(sale.getId(), ana, now)).isEqualTo(QueueSpot.admitted(passUntil));
        assertThat(waitingRoom.spotOf(sale.getId(), bia, now)).isEqualTo(QueueSpot.admitted(passUntil));
        QueueSpot next = waitingRoom.spotOf(sale.getId(), caio, now);
        assertThat(next.position()).isEqualTo(1);
        assertThat(next.untilNextBatch()).isBetween(Duration.ofSeconds(9), Duration.ofSeconds(10));
        // Joining again once let in gives the pass back, not a new place
        assertThat(waitingRoom.join(sale, ana, now)).isEqualTo(QueueSpot.admitted(passUntil));
    }

    @Test
    void theNextBatchWaitsForTheEventsInterval() {
        EventSale sale = waitingRoomSale(1, 1);
        Stream.of(ana, bia).forEach(customer -> waitingRoom.join(sale, customer, now));
        long start = System.nanoTime();

        assertThat(waitingRoom.admitNextBatch(sale, now, passUntil)).containsExactly(ana);
        assertThat(waitingRoom.admitNextBatch(sale, now, passUntil)).isEmpty();
        List<UUID> nextBatch = await().atMost(Duration.ofSeconds(5))
                .pollInterval(Duration.ofMillis(50))
                .until(() -> waitingRoom.admitNextBatch(sale, now, passUntil), batch -> !batch.isEmpty());

        assertThat(nextBatch).containsExactly(bia);
        assertThat(Duration.ofNanos(System.nanoTime() - start)).isGreaterThanOrEqualTo(Duration.ofMillis(900));
    }

    @Test
    void anEmptyLineDoesNotHoldTheNextCustomerBack() {
        EventSale sale = waitingRoomSale(2, 60);

        assertThat(waitingRoom.admitNextBatch(sale, now, passUntil)).isEmpty();
        waitingRoom.join(sale, ana, now);

        assertThat(waitingRoom.admitNextBatch(sale, now, passUntil)).containsExactly(ana);
    }

    @Test
    void aPassThatRanOutSendsTheCustomerToTheEndOfTheLine() {
        EventSale sale = waitingRoomSale(1, 10);
        Stream.of(ana, bia).forEach(customer -> waitingRoom.join(sale, customer, now));
        Instant shortPass = now.plus(Duration.ofMinutes(1));
        assertThat(waitingRoom.admitNextBatch(sale, now, shortPass)).containsExactly(ana);
        Instant later = shortPass.plusMillis(1);

        QueueSpot outside = waitingRoom.spotOf(sale.getId(), ana, later);
        assertThat(outside.isAdmitted()).isFalse();
        assertThat(outside.isInLine()).isFalse();
        assertThat(waitingRoom.join(sale, ana, later).position()).isEqualTo(2);
    }

    @Test
    void customersJoiningAtOnceGetDifferentPlaces() {
        EventSale sale = waitingRoomSale(10, 10);
        List<UUID> customers = Stream.generate(UUID::randomUUID).limit(40).toList();

        List<Long> places;
        try (ExecutorService pool = Executors.newFixedThreadPool(8)) {
            List<CompletableFuture<QueueSpot>> spots = customers.stream()
                    .map(customer -> CompletableFuture.supplyAsync(() -> waitingRoom.join(sale, customer, now), pool))
                    .toList();
            places = spots.stream()
                    .map(CompletableFuture::join)
                    .map(QueueSpot::position)
                    .toList();
        }

        assertThat(places)
                .containsExactlyInAnyOrderElementsOf(
                        LongStream.rangeClosed(1, 40).boxed().toList());
    }

    private EventSale waitingRoomSale(int batchSize, int intervalSeconds) {
        return new EventSale(
                UUID.randomUUID(),
                UUID.randomUUID(),
                "Banda X — Turnê 2027",
                "Arena Centro",
                "São Paulo",
                now.plus(Duration.ofDays(1)),
                4,
                true,
                batchSize,
                intervalSeconds);
    }
}
