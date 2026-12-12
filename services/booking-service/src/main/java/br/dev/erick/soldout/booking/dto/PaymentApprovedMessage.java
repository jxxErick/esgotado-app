package br.dev.erick.soldout.booking.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Payment → booking: the money is in (docs/02-design.md §4). */
public record PaymentApprovedMessage(UUID orderId, UUID paymentId, BigDecimal amount, Instant approvedAt) {

    public static final String TOPIC = "payment.events";
    public static final String TYPE = "PaymentApproved";
}
