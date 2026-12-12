package br.dev.erick.soldout.booking.dto;

import java.util.UUID;

/** Payment → booking: the bank declined the card. */
public record PaymentDeclinedMessage(UUID orderId, UUID paymentId, String reason) {

    public static final String TYPE = "PaymentDeclined";
}
