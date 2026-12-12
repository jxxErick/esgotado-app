package br.dev.erick.soldout.payment.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Payment → booking: the late payment went back to the customer. */
public record PaymentRefundedMessage(UUID orderId, UUID paymentId, BigDecimal amount, Instant refundedAt) {

    public static final String TOPIC = PaymentApprovedMessage.TOPIC;
}
