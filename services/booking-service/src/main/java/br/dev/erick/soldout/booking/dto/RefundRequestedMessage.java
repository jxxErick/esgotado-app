package br.dev.erick.soldout.booking.dto;

import java.util.UUID;

/**
 * Booking → payment: the money arrived after the order ended, give it back (RF18). The reason is ORDER_EXPIRED or
 * ORDER_CANCELLED.
 */
public record RefundRequestedMessage(UUID orderId, String reason) {

    public static final String TOPIC = OrderPlacedMessage.TOPIC;
}
