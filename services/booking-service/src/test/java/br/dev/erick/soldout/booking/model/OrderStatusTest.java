package br.dev.erick.soldout.booking.model;

import static br.dev.erick.soldout.booking.model.OrderStatus.CANCELLED;
import static br.dev.erick.soldout.booking.model.OrderStatus.CONFIRMED;
import static br.dev.erick.soldout.booking.model.OrderStatus.EXPIRED;
import static br.dev.erick.soldout.booking.model.OrderStatus.PENDING_PAYMENT;
import static br.dev.erick.soldout.booking.model.OrderStatus.REFUNDED;
import static br.dev.erick.soldout.booking.model.OrderStatus.REFUND_PENDING;
import static org.assertj.core.api.Assertions.assertThat;

import java.util.Arrays;
import java.util.Map;
import java.util.Set;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;

class OrderStatusTest {

    /** Every move an order makes (docs/02-design.md §7.3); any other pair is refused. */
    private static final Map<OrderStatus, Set<OrderStatus>> MOVES = Map.of(
            PENDING_PAYMENT, Set.of(CONFIRMED, CANCELLED, EXPIRED),
            CANCELLED, Set.of(REFUND_PENDING),
            EXPIRED, Set.of(REFUND_PENDING),
            REFUND_PENDING, Set.of(REFUNDED),
            CONFIRMED, Set.of(),
            REFUNDED, Set.of());

    static Stream<Arguments> everyPair() {
        return Arrays.stream(OrderStatus.values())
                .flatMap(from -> Arrays.stream(OrderStatus.values()).map(to -> Arguments.of(from, to)));
    }

    @ParameterizedTest(name = "{0} → {1}")
    @MethodSource("everyPair")
    void movesOnlyAsTheDesignSays(OrderStatus from, OrderStatus to) {
        assertThat(from.canMoveTo(to)).isEqualTo(MOVES.get(from).contains(to));
    }

    @Test
    void theTableHasEveryStatus() {
        assertThat(MOVES).containsOnlyKeys(OrderStatus.values());
    }
}
