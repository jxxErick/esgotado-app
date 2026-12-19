package br.dev.erick.soldout.booking.repository;

import static org.assertj.core.api.Assertions.assertThat;

import br.dev.erick.soldout.booking.IntegrationTest;
import br.dev.erick.soldout.booking.model.Coupon;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionTemplate;

/** The uses of a coupon on the real schema, with orders racing for them at the same instant. */
@IntegrationTest
class CouponRepositoryTest {

    private static final int BUYERS = 20;
    private static final Duration ANSWER = Duration.ofSeconds(30);

    @Autowired
    private CouponRepository coupons;

    @Autowired
    private TransactionTemplate transactions;

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void twentyOrdersRacingForFiveUsesTakeExactlyFive() throws Exception {
        UUID eventId = openSale();
        Coupon coupon = coupons.save(new Coupon(eventId, "CORRIDA", 10, 5, Instant.now()));
        ExecutorService buyers = Executors.newFixedThreadPool(BUYERS);
        try {
            CyclicBarrier sameInstant = new CyclicBarrier(BUYERS);
            List<Future<Integer>> takes = IntStream.range(0, BUYERS)
                    .mapToObj(buyer -> buyers.submit(() -> {
                        sameInstant.await();
                        return transactions.execute(status -> coupons.takeUse(coupon.getId()));
                    }))
                    .toList();
            int taken = 0;
            for (Future<Integer> take : takes) {
                taken += take.get(ANSWER.toSeconds(), TimeUnit.SECONDS);
            }

            assertThat(taken).isEqualTo(5);
            assertThat(usesTaken(coupon)).isEqualTo(5);
        } finally {
            buyers.shutdownNow();
        }
    }

    @Test
    void givingUsesBackStopsAtNone() {
        UUID eventId = openSale();
        Coupon coupon = coupons.save(new Coupon(eventId, "DEVOLVE", 10, 2, Instant.now()));
        transactions.executeWithoutResult(status -> coupons.takeUse(coupon.getId()));

        Integer givenBack = transactions.execute(status -> coupons.giveBackUse(eventId, "DEVOLVE"));
        Integer givenBackAgain = transactions.execute(status -> coupons.giveBackUse(eventId, "DEVOLVE"));

        assertThat(givenBack).isEqualTo(1);
        assertThat(givenBackAgain).isZero();
        assertThat(usesTaken(coupon)).isZero();
    }

    private UUID openSale() {
        UUID eventId = UUID.randomUUID();
        jdbc.update("""
                insert into event_sale (id, organizer_id, title, venue_name, city, starts_at, max_seats_per_order,
                                        waiting_room_enabled, admission_batch_size, admission_interval_seconds)
                values (?, ?, 'Cupons', 'Sala Cupons', 'Recife', now() + interval '30 days', 4, false, 50, 10)
                """, eventId, UUID.randomUUID());
        return eventId;
    }

    private int usesTaken(Coupon coupon) {
        return jdbc.queryForObject("select used from coupon where id = ?", Integer.class, coupon.getId());
    }
}
