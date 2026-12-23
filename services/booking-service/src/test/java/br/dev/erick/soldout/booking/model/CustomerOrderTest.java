package br.dev.erick.soldout.booking.model;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.OTHER_CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.tuple;

import br.dev.erick.soldout.booking.exception.ConflictException;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class CustomerOrderTest {

    private final Hold hold = activeHold(CUSTOMER);

    @Test
    void takesTheHoldsSeatsCustomerAndTime() {
        CustomerOrder order = pendingOrder(hold);

        assertThat(order.getStatus()).isEqualTo(OrderStatus.PENDING_PAYMENT);
        assertThat(order.isAwaitingPayment()).isTrue();
        assertThat(order.getHoldId()).isNotNull().isEqualTo(hold.getId());
        assertThat(order.getEventId()).isEqualTo(EVENT_ID);
        assertThat(order.getCustomerId()).isEqualTo(CUSTOMER);
        assertThat(order.getPaymentMethod()).isEqualTo(PaymentMethod.PIX);
        assertThat(order.getCouponCode()).isNull();
        assertThat(order.getTicketEmail()).isEqualTo("cliente@example.com");
        assertThat(order.getCreatedAt()).isEqualTo(NOW);
        assertThat(order.getExpiresAt()).isEqualTo(hold.getExpiresAt());
        assertThat(order.getTotalAmount()).isEqualByComparingTo("297.00");
        assertThat(order.getItems()).extracting(OrderItem::getSeatId).containsExactly(A1, A2);
        assertThat(order.getItems()).extracting(OrderItem::getPosition).containsExactly(0, 1);
        assertThat(order.getItems().get(1).total()).isEqualByComparingTo("99.00");
        assertThat(order.getItems())
                .extracting(
                        OrderItem::getSectorName,
                        OrderItem::getRowLabel,
                        OrderItem::getNumber,
                        OrderItem::getTicketType,
                        OrderItem::getUnitPrice,
                        OrderItem::getServiceFee)
                .containsExactly(
                        tuple("Pista", "A", 1, TicketType.FULL, new BigDecimal("180.00"), new BigDecimal("18.00")),
                        tuple("Pista", "A", 2, TicketType.HALF, new BigDecimal("90.00"), new BigDecimal("9.00")));
        assertThat(order.isOwnedBy(CUSTOMER)).isTrue();
        assertThat(order.isOwnedBy(OTHER_CUSTOMER)).isFalse();
    }

    @Test
    void keepsTheCouponItWasPlacedWith() {
        CustomerOrder order = pendingOrder(hold, "NATAL25");

        assertThat(order.getCouponCode()).isEqualTo("NATAL25");
    }

    @Test
    void confirmsOnceAndKeepsWhen() {
        CustomerOrder order = pendingOrder(hold);

        order.confirm(NOW.plusSeconds(40));

        assertThat(order.getStatus()).isEqualTo(OrderStatus.CONFIRMED);
        assertThat(order.getConfirmedAt()).isEqualTo(NOW.plusSeconds(40));
        assertThatThrownBy(() -> order.expire(NOW.plusSeconds(41)))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Esse pedido já foi encerrado.");
    }

    @Test
    void aLatePaymentTurnsAnExpiredOrderIntoARefund() {
        CustomerOrder order = pendingOrder(hold);

        order.expire(NOW);
        order.requestRefund(NOW.plusSeconds(5));
        order.markRefunded(NOW.plusSeconds(9));

        assertThat(order.getStatus()).isEqualTo(OrderStatus.REFUNDED);
        assertThat(order.getUpdatedAt()).isEqualTo(NOW.plusSeconds(9));
    }

    @Test
    void onlyAnOrderThatEndedUnpaidCanBeRefunded() {
        CustomerOrder pending = pendingOrder(hold);
        CustomerOrder confirmed = pendingOrder(hold);
        confirmed.confirm(NOW);

        assertThatThrownBy(() -> pending.requestRefund(NOW)).isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> confirmed.requestRefund(NOW)).isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> pending.markRefunded(NOW)).isInstanceOf(ConflictException.class);
    }

    @Test
    void aCancelledOrderNoLongerWaitsForPayment() {
        CustomerOrder order = pendingOrder(hold);

        order.cancel(NOW);

        assertThat(order.isAwaitingPayment()).isFalse();
        assertThatThrownBy(() -> order.confirm(NOW)).isInstanceOf(ConflictException.class);
    }

    @Test
    void aPaidHoldIsConvertedOnce() {
        hold.convert(NOW);

        assertThat(hold.getStatus()).isEqualTo(HoldStatus.CONVERTED);
        assertThatThrownBy(() -> hold.expire(NOW)).isInstanceOf(ConflictException.class);
    }
}
