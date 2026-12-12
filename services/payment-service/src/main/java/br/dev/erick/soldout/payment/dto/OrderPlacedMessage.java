package br.dev.erick.soldout.payment.dto;

import br.dev.erick.soldout.payment.model.PaymentMethod;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** What payment reads from booking's OrderPlaced (docs/02-design.md §4); payment keeps its own copy of the contract. */
public record OrderPlacedMessage(
        UUID orderId,
        UUID customerId,
        UUID eventId,
        BigDecimal amount,
        PaymentMethod paymentMethod,
        Instant expiresAt) {

    public static final String TOPIC = "order.events";
    public static final String TYPE = "OrderPlaced";
}
