package br.dev.erick.soldout.booking.dto;

import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.PaymentMethod;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Booking → payment: charge this order before it expires (docs/02-design.md §4). */
public record OrderPlacedMessage(
        UUID orderId,
        UUID customerId,
        UUID eventId,
        BigDecimal amount,
        PaymentMethod paymentMethod,
        Instant expiresAt) {

    public static final String TOPIC = "order.events";

    public static OrderPlacedMessage of(CustomerOrder order) {
        return new OrderPlacedMessage(
                order.getId(),
                order.getCustomerId(),
                order.getEventId(),
                order.getTotalAmount(),
                order.getPaymentMethod(),
                order.getExpiresAt());
    }
}
