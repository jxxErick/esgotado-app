package br.dev.erick.soldout.payment.model;

import static br.dev.erick.soldout.payment.model.PaymentStatus.APPROVED;
import static br.dev.erick.soldout.payment.model.PaymentStatus.AWAITING_PAYMENT;
import static br.dev.erick.soldout.payment.model.PaymentStatus.CANCELLED;
import static br.dev.erick.soldout.payment.model.PaymentStatus.DECLINED;
import static br.dev.erick.soldout.payment.model.PaymentStatus.EXPIRED;
import static br.dev.erick.soldout.payment.model.PaymentStatus.PENDING;
import static br.dev.erick.soldout.payment.model.PaymentStatus.REFUNDED;
import static org.assertj.core.api.Assertions.assertThat;

import java.util.Arrays;
import java.util.Map;
import java.util.Set;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;

class PaymentStatusTest {

    /**
     * Every move a payment makes (docs/02-design.md §7.3); any other pair is refused. PENDING goes anywhere but back or
     * to a refund, because a webhook may arrive before the charge is recorded; the money always wins over a cancel.
     */
    private static final Map<PaymentStatus, Set<PaymentStatus>> MOVES = Map.of(
            PENDING, Set.of(AWAITING_PAYMENT, APPROVED, DECLINED, CANCELLED, EXPIRED),
            AWAITING_PAYMENT, Set.of(APPROVED, DECLINED, CANCELLED, EXPIRED),
            CANCELLED, Set.of(APPROVED),
            EXPIRED, Set.of(APPROVED),
            APPROVED, Set.of(REFUNDED),
            DECLINED, Set.of(),
            REFUNDED, Set.of());

    static Stream<Arguments> everyPair() {
        return Arrays.stream(PaymentStatus.values())
                .flatMap(from -> Arrays.stream(PaymentStatus.values()).map(to -> Arguments.of(from, to)));
    }

    @ParameterizedTest(name = "{0} → {1}")
    @MethodSource("everyPair")
    void movesOnlyAsTheDesignSays(PaymentStatus from, PaymentStatus to) {
        assertThat(from.canMoveTo(to)).isEqualTo(MOVES.get(from).contains(to));
    }

    @Test
    void theTableHasEveryStatus() {
        assertThat(MOVES).containsOnlyKeys(PaymentStatus.values());
    }
}
