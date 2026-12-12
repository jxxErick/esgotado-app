package br.dev.erick.soldout.booking.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Payment → booking: the money went back to the customer. */
public record PaymentRefundedMessage(UUID orderId, UUID paymentId, BigDecimal amount, Instant refundedAt) {

    public static final String TYPE = "PaymentRefunded";
}
