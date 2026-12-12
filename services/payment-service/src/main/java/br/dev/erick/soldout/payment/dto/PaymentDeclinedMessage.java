package br.dev.erick.soldout.payment.dto;

import java.util.UUID;

/** Payment → booking: the bank declined the card. */
public record PaymentDeclinedMessage(UUID orderId, UUID paymentId, String reason) {

    public static final String TOPIC = PaymentApprovedMessage.TOPIC;
}
